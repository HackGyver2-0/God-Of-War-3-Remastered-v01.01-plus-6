include		/masm32/include/windows.inc
include		/masm32/include/kernel32.inc 
include		/masm32/include/user32.inc 
include     /masm32/include/gdi32.inc  
include     /masm32/include/ws2_32.inc
include		/masm32/include/comctl32.inc
include		XXControls.inc

includelib	/masm32/lib/kernel32.lib
includelib	/masm32/lib/user32.lib 
includelib 	/masm32/lib/gdi32.lib
includelib	/masm32/lib/comctl32.lib
includelib	/masm32/lib/ws2_32.lib
includelib	XXControls.lib


DlgProc		PROTO	:DWORD,:DWORD,:DWORD,:DWORD
    DoConnect       PROTO :DWORD
    ToggleInfHealth PROTO :DWORD
DrawXXControlButtons    PROTO :DWORD

    ps4dbg_Init         PROTO
    ps4dbg_Cleanup      PROTO
    ps4dbg_Connect      PROTO :DWORD
    ps4dbg_GetPID       PROTO :DWORD
    ps4dbg_WriteMemory  PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
    ps4dbg_ReadMemory   PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
    SetControlsEnabled  PROTO :DWORD,:DWORD
    ApplySize           PROTO :DWORD,:DWORD
    ApplySpeed          PROTO :DWORD,:DWORD
    SendOrbs            PROTO :DWORD
    ps4dbg_Notify       PROTO :DWORD,:DWORD

; -------------------------------------------------------
; DBG / DBGP
;   En debug   : ml.exe /DDEBUG -> strings + appels compiles
;   En release : rien du tout dans le binaire (zero octet)
; Usage build :
;   debug   -> ml.exe /c /coff /Cp /nologo /DDEBUG bones.asm
;   release -> ml.exe /c /coff /Cp /nologo bones.asm
; -------------------------------------------------------
IFDEF DEBUG
DBG MACRO strLabel
    invoke OutputDebugStringA, ADDR strLabel
ENDM

DBGP MACRO pszDyn
    invoke OutputDebugStringA, pszDyn
ENDM
ELSE
DBG MACRO strLabel
ENDM

DBGP MACRO pszDyn
ENDM
ENDIF

.const
    IDD_MAIN            equ 101
    IDC_EDIT_IP         equ 1001
    IDC_BTN_CONNECT     equ 1002
    IDC_STATIC_STATUS   equ 1003
    IDC_CHK_INFHEALTH   equ 1011
    IDC_CHK_SIZE        equ 1012
    IDC_SLIDER_SIZE     equ 1013
    IDC_STATIC_SIZEVAL  equ 1014
    IDC_CHK_SPEED       equ 1016
    IDC_SLIDER_SPEED    equ 1017
    IDC_STATIC_SPEEDVAL equ 1018
    IDC_EDIT_ORBS       equ 1019
    IDC_BTN_ORBS        equ 1020
    IDC_CHK_MAGIC       equ 1021
    IDC_CHK_ITEM        equ 1022
    IDC_BUTTON9010      equ 9010
    BST_CHECKED         equ 1
    TBM_GETPOS          equ 0400h
    TBM_SETTICFREQ      equ 0414h

.data
WindowTitle	db "GoW3 trainer by Hackgyver",0
r3kt			RECT	<>

PUBLIC g_sock
g_sock          dd INVALID_SOCKET

PUBLIC g_pid
g_pid           dd 0

IFDEF DEBUG
PUBLIC g_debugMode
g_debugMode     dd 1
ENDIF
g_xWnd          dd 0

include ps4dbg_inc.asm


szProcName       db "eboot.bin", 0
szConnected      db "Statut : Connecte  -  eboot.bin trouve", 0
szNoProc         db "Statut : Connecte mais eboot.bin introuvable", 0
szConnErr        db "Statut : Erreur de connexion TCP", 0
szNotifConn      db "Hackgyver GoW3 plus 6 Trainer connecte !", 0

PATCH_ADDR_LO   equ 004503F5h
PATCH_ADDR_HI   equ 000000000h
PATCH_SIZE      equ 9

SIZE_ADDR_LO    equ 0298D4CB8h
SIZE_ADDR_HI    equ 000000002h
SIZE_BYTES      equ 4

SPEED_ADDR_LO   equ 0298D4CBCh
SPEED_ADDR_HI   equ 000000002h

ORBS_ADDR_LO    equ 0298D7358h
ORBS_ADDR_HI    equ 000000002h

MAGIC_ADDR_LO   equ 000472CC8h
MAGIC_ADDR_HI   equ 000000000h
MAGIC_SIZE      equ 4

ITEM_ADDR_LO    equ 000472D83h
ITEM_ADDR_HI    equ 000000000h
ITEM_SIZE       equ 4

SLIDER_MIN      equ 1
SLIDER_MAX      equ 50
SLIDER_DEFAULT  equ 10

bytesPatched    db 0C4h, 0C1h, 07Ah, 010h, 085h, 0D0h, 001h, 000h, 000h
bytesOriginal   db 0C4h, 0C1h, 07Ah, 011h, 085h, 0CCh, 001h, 000h, 000h

bytesmagicPatch db 0F3h, 00Fh, 010h, 0C1h
bytesmagicOrig  db 0C5h, 0FAh, 05Dh, 0C1h

bytesitemPatch  db 0F3h, 00Fh, 010h, 0C1h
bytesitemOrig   db 0C5h, 0FAh, 05Dh, 0C1h

; --- Strings debug (bones.asm) : compilees seulement si /DDEBUG ---
IFDEF DEBUG
dbg_WinMain_Start    db "[GOW3] WinMain: demarrage", 0
dbg_WinMain_WsaOK    db "[GOW3] WinMain: WSAStartup OK", 0
dbg_WinMain_WsaFail  db "[GOW3] WinMain: WSAStartup ECHEC - abandon", 0
dbg_WinMain_DlgShow  db "[GOW3] WinMain: DialogBox affiche", 0
dbg_WinMain_DlgEnd   db "[GOW3] WinMain: DialogBox ferme, cleanup", 0

dbg_Dlg_Init         db "[GOW3] DialogProc: WM_INITDIALOG", 0
dbg_Dlg_CmdConnect   db "[GOW3] DialogProc: WM_COMMAND -> bouton Connecter", 0
dbg_Dlg_CmdCheck     db "[GOW3] DialogProc: WM_COMMAND -> checkbox InfHealth", 0
dbg_Dlg_Close        db "[GOW3] DialogProc: WM_CLOSE", 0

dbg_Conn_IPLu        db "[GOW3] DoConnect: IP lue -> ", 0
dbg_Conn_IPVide      db "[GOW3] DoConnect: IP vide, abandon", 0
dbg_Conn_TCPStart    db "[GOW3] DoConnect: tentative connexion TCP...", 0
dbg_Conn_TCPOk       db "[GOW3] DoConnect: TCP connecte OK", 0
dbg_Conn_TCPFail     db "[GOW3] DoConnect: TCP ECHEC (IP incorrecte ? PS4 eteinte ?)", 0
dbg_Conn_PIDSearch   db "[GOW3] DoConnect: recherche eboot.bin...", 0
dbg_Conn_PIDFound    db "[GOW3] DoConnect: eboot.bin trouve ! PID=", 0
dbg_Conn_PIDNotFound db "[GOW3] DoConnect: eboot.bin introuvable (jeu lance ?)", 0
dbg_Conn_NotifOK     db "[GOW3] DoConnect: notification PS4 envoyee", 0

dbg_Tog_NoPID        db "[GOW3] ToggleInfHealth: g_pid=0, rien a faire", 0
dbg_Tog_Enable       db "[GOW3] ToggleInfHealth: ACTIVATION patch vie infinie", 0
dbg_Tog_Disable      db "[GOW3] ToggleInfHealth: DESACTIVATION patch vie infinie", 0
dbg_Tog_WriteOK      db "[GOW3] ToggleInfHealth: WriteMemory OK", 0
dbg_Tog_WriteFail    db "[GOW3] ToggleInfHealth: WriteMemory ECHEC (socket perdu ?)", 0
ENDIF

szStatusON      db "Statut : Sante illimitee ACTIVE", 0
szNotifON       db "Sante illimitee : Activee !", 0
szNotifOFF      db "Sante illimitee : Desactivee !", 0
szStatusOFF     db "Statut : Vie infinie DESACTIVEE", 0
szStatusFail    db "Statut : ECHEC WriteMemory !", 0

szNotifSizeON   db "Taille Kratos : Modifiee !", 0
szNotifSizeOFF  db "Taille Kratos : Restauree !", 0
szNotifSpeedON  db "Vitesse Kratos : Modifiee !", 0
szNotifSpeedOFF db "Vitesse Kratos : Restauree !", 0
szNotifOrbs     db "Orbes rouges modifies !", 0
szNotifMagicON  db "Magie illimitee : Activee !", 0
szNotifMagicOFF db "Magie illimitee : Desactivee !", 0
szNotifItemON   db "Item illimitee : Active !", 0
szNotifItemOFF  db "Item illimitee : Desactive !", 0
szOrbsEmpty     db "13333337", 0
szDefaultIP     db "192.168.1.86", 0
szSizeDivisor   dd 10

szMSSansSerif   db "MS Sans Serif", 0

.data?
hInstance	dd	?
hIMG		dd	?
hBrush		dd 	?
CubeThread	dd  ?
ThreadId    dd  ?
cubedc		dd ?

readBuf      BYTE  16 dup(?)
sizeFloat    BYTE   4 dup(?)
sizeOriginal BYTE   4 dup(?)
szSizeLabel  BYTE  16 dup(?)
speedFloat   BYTE   4 dup(?)
speedOrig    BYTE   4 dup(?)
szIPBuf      BYTE  32 dup(?)

$invoke MACRO Fun:REQ, A:VARARG
  IFB <A>
    invoke Fun
  ELSE
    invoke Fun, A
  ENDIF
  EXITM <eax>
ENDM
