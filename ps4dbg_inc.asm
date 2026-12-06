; ============================================================
;  ps4dbg_inc.asm  -  Couche TCP / protocole ps4debug v1.1.19
;  VERSION RELEASE : fonctions debug supprimees
; ============================================================

SOCKADDR_IN STRUCT
    sin_family  WORD  ?
    sin_port    WORD  ?
    sin_addr    DWORD ?
    sin_zero    BYTE  8 dup(?)
SOCKADDR_IN ENDS

PS4DBG_PORT         equ 744
PS4DBG_MAGIC        equ 0FFAABBCCh

CMD_PROC_LIST       equ 0BDAA0001h
CMD_MEMORY_WRITE    equ 0BDAA0003h
CMD_MEMORY_READ     equ 0BDAA0002h
CMD_NOTIFY          equ 0BDDD0004h

PROCLIST_BUFSZ      equ 4096
PROC_ENTRY_SZ       equ 36

WRITE_MEM_PAYLOAD STRUCT
    wpid        DWORD ?
    addrLo      DWORD ?
    addrHi      DWORD ?
    wlength     DWORD ?
WRITE_MEM_PAYLOAD ENDS

.data

; Strings de debug ps4dbg : compilees seulement si /DDEBUG
IFDEF DEBUG
dbg_Init_OK          db "[ps4dbg] WSAStartup OK", 0
dbg_Init_Fail        db "[ps4dbg] WSAStartup ECHEC", 0

dbg_Conn_Socket      db "[ps4dbg] socket() cree", 0
dbg_Conn_SocketFail  db "[ps4dbg] socket() ECHEC", 0
dbg_Conn_Connecting  db "[ps4dbg] connect() en cours...", 0
dbg_Conn_OK          db "[ps4dbg] connect() OK", 0
dbg_Conn_Fail        db "[ps4dbg] connect() ECHEC", 0
dbg_WSA_CONNREFUSED  db "[ps4dbg] WSAECONNREFUSED : ps4debug injecte ?", 0
dbg_WSA_TIMEDOUT     db "[ps4dbg] WSAETIMEDOUT : IP incorrecte ?", 0
dbg_WSA_NETUNREACH   db "[ps4dbg] WSAENETUNREACH : meme reseau ?", 0
dbg_WSA_HOSTUNREACH  db "[ps4dbg] WSAEHOSTUNREACH", 0
dbg_WSA_ADDRINUSE    db "[ps4dbg] WSAEADDRINUSE", 0
dbg_WSA_OTHER        db "[ps4dbg] erreur winsock inconnue", 0

dbg_Send_OK          db "[ps4dbg] SEND OK", 0
dbg_Send_Fail        db "[ps4dbg] SEND ECHEC !", 0
dbg_Recv_Start       db "[ps4dbg] RECV...", 0
dbg_Recv_OK          db "[ps4dbg] RECV OK", 0
dbg_Recv_Fail        db "[ps4dbg] RECV ECHEC !", 0

dbg_Cmd_OK           db "[ps4dbg] CMD envoye OK", 0
dbg_Status_Read      db "[ps4dbg] ACK lecture...", 0
dbg_Status_OK        db "[ps4dbg] ACK OK", 0
dbg_Status_Fail      db "[ps4dbg] ACK ECHEC !", 0

dbg_WM_Start         db "[ps4dbg] WriteMemory...", 0
dbg_WM_NoSock        db "[ps4dbg] WriteMemory: socket invalide", 0
dbg_WM_ACK1          db "[ps4dbg] ACK1 OK", 0
dbg_WM_ACK2          db "[ps4dbg] PATCH OK", 0
dbg_WM_Fail          db "[ps4dbg] WriteMemory ECHEC !", 0

dbg_Notif_Start      db "[ps4dbg] Notify...", 0
dbg_Notif_OK         db "[ps4dbg] Notify OK", 0
dbg_Notif_Fail       db "[ps4dbg] Notify ECHEC !", 0

dbg_PID_Start        db "[ps4dbg] GetPID...", 0
dbg_PID_CmdOK        db "[ps4dbg] CMD_PROC_LIST envoye", 0
dbg_PID_ACK          db "[ps4dbg] ACK liste OK", 0
dbg_PID_ListOK       db "[ps4dbg] liste recue OK", 0
dbg_PID_Scanning     db "[ps4dbg] scan des noms...", 0
dbg_PID_Checking     db "[ps4dbg] process: ", 0
dbg_PID_Found        db "[ps4dbg] eboot.bin TROUVE !", 0
dbg_PID_NotFound     db "[ps4dbg] eboot.bin non trouve", 0
dbg_PID_BufOvf       db "[ps4dbg] buffer trop petit !", 0
dbg_PID_Fail         db "[ps4dbg] ECHEC reseau", 0
dbg_PID_NoSock       db "[ps4dbg] socket invalide", 0

dbg_Sep              db "[ps4dbg]----------------------------", 0
ENDIF

.data?
IFDEF DEBUG
dumpLineBuf     BYTE 128 dup(?)
dumpNumBuf      BYTE 32  dup(?)
ENDIF

.code

; ============================================================
;  ps4dbg_Init
; ============================================================
ps4dbg_Init PROC
    LOCAL wsa:WSADATA
    DBG dbg_Sep
    invoke WSAStartup, 0202h, ADDR wsa
    cmp eax, 0
    jne Init_Fail
    DBG dbg_Init_OK
    xor eax, eax
    ret
Init_Fail:
    DBG dbg_Init_Fail
    or eax, -1
    ret
ps4dbg_Init ENDP

; ============================================================
;  ps4dbg_Cleanup
; ============================================================
ps4dbg_Cleanup PROC
    invoke WSACleanup
    ret
ps4dbg_Cleanup ENDP

; ============================================================
;  ps4dbg_Connect
; ============================================================
ps4dbg_Connect PROC pszIP:DWORD
    LOCAL sockAddr:SOCKADDR_IN
    LOCAL hSock:DWORD

    DBG dbg_Sep
    DBG dbg_Conn_Connecting
    DBGP pszIP

    invoke socket, AF_INET, SOCK_STREAM, IPPROTO_TCP
    cmp eax, INVALID_SOCKET
    je  Connect_SocketFail
    mov hSock, eax
    DBG dbg_Conn_Socket

    mov sockAddr.sin_family, AF_INET
    invoke htons, PS4DBG_PORT
    mov sockAddr.sin_port, ax
    invoke inet_addr, pszIP
    mov sockAddr.sin_addr, eax

    invoke connect, hSock, ADDR sockAddr, SIZEOF SOCKADDR_IN
    cmp eax, SOCKET_ERROR
    je  Connect_ConnFail

    DBG dbg_Conn_OK
    mov eax, hSock
    mov g_sock, eax
    xor eax, eax
    ret

Connect_ConnFail:
    DBG dbg_Conn_Fail
    invoke WSAGetLastError
    cmp eax, 10061
    jne ConnFail_Timeout
    DBG dbg_WSA_CONNREFUSED
    jmp ConnFail_Close
ConnFail_Timeout:
    cmp eax, 10060
    jne ConnFail_NetUnreach
    DBG dbg_WSA_TIMEDOUT
    jmp ConnFail_Close
ConnFail_NetUnreach:
    cmp eax, 10051
    jne ConnFail_HostUnreach
    DBG dbg_WSA_NETUNREACH
    jmp ConnFail_Close
ConnFail_HostUnreach:
    cmp eax, 10065
    jne ConnFail_AddrInUse
    DBG dbg_WSA_HOSTUNREACH
    jmp ConnFail_Close
ConnFail_AddrInUse:
    cmp eax, 10048
    jne ConnFail_Other
    DBG dbg_WSA_ADDRINUSE
    jmp ConnFail_Close
ConnFail_Other:
    DBG dbg_WSA_OTHER
ConnFail_Close:
    invoke closesocket, hSock
    or  eax, -1
    ret

Connect_SocketFail:
    DBG dbg_Conn_SocketFail
    or  eax, -1
    ret
ps4dbg_Connect ENDP

; ============================================================
;  ps4dbg_Disconnect
; ============================================================
ps4dbg_Disconnect PROC
    cmp g_sock, INVALID_SOCKET
    je  Disconnect_Done
    invoke closesocket, g_sock
    mov g_sock, INVALID_SOCKET
Disconnect_Done:
    ret
ps4dbg_Disconnect ENDP

; ============================================================
;  _SendAll
; ============================================================
_SendAll PROC pBuf:DWORD, cbLen:DWORD
    LOCAL remaining:DWORD
    LOCAL lptr:DWORD

    mov eax, cbLen
    mov remaining, eax
    mov eax, pBuf
    mov lptr, eax

SendAll_Loop:
    cmp remaining, 0
    je  SendAll_OK
    invoke send, g_sock, lptr, remaining, 0
    cmp eax, SOCKET_ERROR
    je  SendAll_Fail
    cmp eax, 0
    je  SendAll_Fail
    add lptr, eax
    sub remaining, eax
    jmp SendAll_Loop

SendAll_OK:
    DBG dbg_Send_OK
    xor eax, eax
    ret
SendAll_Fail:
    DBG dbg_Send_Fail
    or  eax, -1
    ret
_SendAll ENDP

; ============================================================
;  _RecvAll
; ============================================================
_RecvAll PROC pBuf:DWORD, cbLen:DWORD
    LOCAL remaining:DWORD
    LOCAL lptr:DWORD

    DBG dbg_Recv_Start
    mov eax, cbLen
    mov remaining, eax
    mov eax, pBuf
    mov lptr, eax

RecvAll_Loop:
    cmp remaining, 0
    je  RecvAll_OK
    invoke recv, g_sock, lptr, remaining, 0
    cmp eax, SOCKET_ERROR
    je  RecvAll_Fail
    cmp eax, 0
    je  RecvAll_Fail
    add lptr, eax
    sub remaining, eax
    jmp RecvAll_Loop

RecvAll_OK:
    DBG dbg_Recv_OK
    xor eax, eax
    ret
RecvAll_Fail:
    DBG dbg_Recv_Fail
    or  eax, -1
    ret
_RecvAll ENDP

; ============================================================
;  _SendCmd  :  magic(4) + cmd(4) + length(4) = 12 octets
; ============================================================
_SendCmd PROC dwCmd:DWORD, dwLen:DWORD
    LOCAL hdr[12]:BYTE

    mov DWORD PTR hdr[0], PS4DBG_MAGIC
    mov eax, dwCmd
    mov DWORD PTR hdr[4], eax
    mov eax, dwLen
    mov DWORD PTR hdr[8], eax

    invoke _SendAll, ADDR hdr, 12
    cmp eax, 0
    jne SendCmd_Fail
    DBG dbg_Cmd_OK
    xor eax, eax
    ret
SendCmd_Fail:
    or eax, -1
    ret
_SendCmd ENDP

; ============================================================
;  _ReadStatus  :  lit ACK 4 bytes
; ============================================================
_ReadStatus PROC
    LOCAL status:DWORD

    DBG dbg_Status_Read
    invoke _RecvAll, ADDR status, 4
    cmp eax, 0
    jne ReadStatus_Fail

    cmp status, 080000000h
    je  ReadStatus_OK
    cmp status, 0
    jne ReadStatus_Fail
ReadStatus_OK:
    DBG dbg_Status_OK
    xor eax, eax
    ret
ReadStatus_Fail:
    DBG dbg_Status_Fail
    or eax, -1
    ret
_ReadStatus ENDP

; ============================================================
;  ps4dbg_WriteMemory
; ============================================================
ps4dbg_WriteMemory PROC pid:DWORD, addrLo:DWORD, addrHi:DWORD,
                         pData:DWORD, cbLen:DWORD
    LOCAL payload:WRITE_MEM_PAYLOAD

    DBG dbg_Sep
    DBG dbg_WM_Start

    cmp g_sock, INVALID_SOCKET
    jne WM_GoAhead
    DBG dbg_WM_NoSock
    or  eax, -1
    ret

WM_GoAhead:
    mov eax, pid
    mov payload.wpid, eax
    mov eax, addrLo
    mov payload.addrLo, eax
    mov eax, addrHi
    mov payload.addrHi, eax
    mov eax, cbLen
    mov payload.wlength, eax

    invoke _SendCmd, CMD_MEMORY_WRITE, SIZEOF WRITE_MEM_PAYLOAD
    cmp eax, 0
    jne WM_Fail

    invoke _SendAll, ADDR payload, SIZEOF WRITE_MEM_PAYLOAD
    cmp eax, 0
    jne WM_Fail

    invoke _ReadStatus
    cmp eax, 0
    jne WM_Fail
    DBG dbg_WM_ACK1

    invoke _SendAll, pData, cbLen
    cmp eax, 0
    jne WM_Fail
    DBG dbg_WM_ACK2

    DBG dbg_Sep
    xor eax, eax
    ret

WM_Fail:
    DBG dbg_WM_Fail
    DBG dbg_Sep
    or  eax, -1
    ret
ps4dbg_WriteMemory ENDP

; ============================================================
;  ps4dbg_Notify
; ============================================================
ps4dbg_Notify PROC msgType:DWORD, pszMsg:DWORD
    LOCAL hdrPayload[8]:BYTE
    LOCAL msgLen:DWORD

    DBG dbg_Sep
    DBG dbg_Notif_Start

    cmp g_sock, INVALID_SOCKET
    je  Notify_Fail

    invoke lstrlenA, pszMsg
    add eax, 1
    mov msgLen, eax

    invoke _SendCmd, CMD_NOTIFY, 8
    cmp eax, 0
    jne Notify_Fail

    mov eax, msgType
    mov DWORD PTR hdrPayload[0], eax
    mov eax, msgLen
    mov DWORD PTR hdrPayload[4], eax
    invoke _SendAll, ADDR hdrPayload, 8
    cmp eax, 0
    jne Notify_Fail

    invoke _SendAll, pszMsg, msgLen
    cmp eax, 0
    jne Notify_Fail

    invoke _ReadStatus
    cmp eax, 0
    jne Notify_Fail

    DBG dbg_Notif_OK
    DBG dbg_Sep
    xor eax, eax
    ret

Notify_Fail:
    DBG dbg_Notif_Fail
    DBG dbg_Sep
    or  eax, -1
    ret
ps4dbg_Notify ENDP

; ============================================================
;  ps4dbg_GetPID
; ============================================================
ps4dbg_GetPID PROC pszProcName:DWORD
    LOCAL buf[PROCLIST_BUFSZ]:BYTE
    LOCAL count:DWORD
    LOCAL i:DWORD
    LOCAL pEntry:DWORD
    LOCAL pidFound:DWORD
    LOCAL totalBytes:DWORD
    LOCAL pName:DWORD

    DBG dbg_Sep
    DBG dbg_PID_Start
    mov pidFound, 0

    cmp g_sock, INVALID_SOCKET
    je  GetPID_NoSock

    invoke _SendCmd, CMD_PROC_LIST, 0
    cmp eax, 0
    jne GetPID_Fail
    DBG dbg_PID_CmdOK

    invoke _ReadStatus
    cmp eax, 0
    jne GetPID_Fail
    DBG dbg_PID_ACK

    invoke _RecvAll, ADDR count, 4
    cmp eax, 0
    jne GetPID_Fail

    mov eax, count
    imul eax, PROC_ENTRY_SZ
    cmp eax, PROCLIST_BUFSZ
    jae GetPID_BufOvf
    mov totalBytes, eax

    invoke _RecvAll, ADDR buf, totalBytes
    cmp eax, 0
    jne GetPID_Fail
    DBG dbg_PID_ListOK
    DBG dbg_PID_Scanning

    lea eax, buf
    mov pEntry, eax
    mov i, 0

GetPID_Loop:
    mov eax, i
    cmp eax, count
    jae GetPID_NotFound

    mov eax, pEntry
    mov pName, eax
IFDEF DEBUG
    invoke OutputDebugStringA, ADDR dbg_PID_Checking
    invoke OutputDebugStringA, pName
ENDIF
    invoke lstrcmpiA, pName, pszProcName
    cmp eax, 0
    jne GetPID_Next

    mov eax, pEntry
    add eax, 32
    mov eax, [eax]
    mov pidFound, eax
    mov g_pid, eax
    DBG dbg_PID_Found
    DBG dbg_Sep
    jmp GetPID_Done

GetPID_Next:
    add pEntry, PROC_ENTRY_SZ
    inc i
    jmp GetPID_Loop

GetPID_NotFound:
    DBG dbg_PID_NotFound
    jmp GetPID_End

GetPID_BufOvf:
    DBG dbg_PID_BufOvf
    jmp GetPID_End

GetPID_Fail:
    DBG dbg_PID_Fail
    jmp GetPID_End

GetPID_NoSock:
    DBG dbg_PID_NoSock

GetPID_End:
    DBG dbg_Sep

GetPID_Done:
    mov eax, pidFound
    ret
ps4dbg_GetPID ENDP

; ============================================================
;  ps4dbg_ReadMemory
;    Lit cbLen bytes a addrLo:addrHi dans le process pid
;    Stocke le resultat dans pBuf
;    Retourne EAX = 0 si OK
; ============================================================
ps4dbg_ReadMemory PROC pid:DWORD, addrLo:DWORD, addrHi:DWORD,
                        pBuf:DWORD, cbLen:DWORD
    LOCAL payload:WRITE_MEM_PAYLOAD

    DBG dbg_Sep

    cmp g_sock, INVALID_SOCKET
    jne RM_GoAhead
    DBG dbg_WM_NoSock
    or  eax, -1
    ret

RM_GoAhead:
    mov eax, pid
    mov payload.wpid, eax
    mov eax, addrLo
    mov payload.addrLo, eax
    mov eax, addrHi
    mov payload.addrHi, eax
    mov eax, cbLen
    mov payload.wlength, eax

    invoke _SendCmd, CMD_MEMORY_READ, SIZEOF WRITE_MEM_PAYLOAD
    cmp eax, 0
    jne RM_Fail

    invoke _SendAll, ADDR payload, SIZEOF WRITE_MEM_PAYLOAD
    cmp eax, 0
    jne RM_Fail

    invoke _ReadStatus
    cmp eax, 0
    jne RM_Fail

    invoke _RecvAll, pBuf, cbLen
    cmp eax, 0
    jne RM_Fail

    DBG dbg_Recv_OK
    xor eax, eax
    ret

RM_Fail:
    DBG dbg_Recv_Fail
    or  eax, -1
    ret
ps4dbg_ReadMemory ENDP
