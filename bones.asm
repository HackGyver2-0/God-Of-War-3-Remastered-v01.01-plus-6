.686
.model	flat, stdcall
option	casemap :none

include		bones.inc
include 	rotatingcube.asm

.data
g_hDlg      dd 0
g_connected dd 0

szBtnConnect    db "Connecter", 0
szBtnDisconnect db "Deconnecter", 0
szDisconnected2 db "Statut : Deconnecte", 0

.code

start:
    DBG dbg_WinMain_Start
	invoke	GetModuleHandle, NULL
	mov	hInstance, eax

    invoke ps4dbg_Init
    cmp eax, 0
    jne WinMain_WsaFail

    DBG dbg_WinMain_WsaOK
    DBG dbg_WinMain_DlgShow
	
	invoke	InitCommonControls
	invoke	DialogBoxParam, hInstance, IDD_MAIN, 0, offset DlgProc, 0
	DBG dbg_WinMain_DlgEnd
    invoke ps4dbg_Cleanup
	invoke	ExitProcess, eax
WinMain_WsaFail:
    invoke ExitProcess, 1

; ------------------------------------------------------------
;  DoDisconnect
; ------------------------------------------------------------
DoDisconnect PROC hDlgArg:DWORD
    invoke IsDlgButtonChecked, hDlgArg, IDC_CHK_INFHEALTH
    .if eax == BST_CHECKED
        invoke ps4dbg_WriteMemory, g_pid, PATCH_ADDR_LO, PATCH_ADDR_HI, ADDR bytesOriginal, PATCH_SIZE
        invoke CheckDlgButton, hDlgArg, IDC_CHK_INFHEALTH, BST_UNCHECKED
    .endif
    invoke IsDlgButtonChecked, hDlgArg, IDC_CHK_MAGIC
    .if eax == BST_CHECKED
        invoke ps4dbg_WriteMemory, g_pid, MAGIC_ADDR_LO, MAGIC_ADDR_HI, ADDR bytesmagicOrig, MAGIC_SIZE
        invoke CheckDlgButton, hDlgArg, IDC_CHK_MAGIC, BST_UNCHECKED
    .endif
    invoke IsDlgButtonChecked, hDlgArg, IDC_CHK_ITEM
    .if eax == BST_CHECKED
        invoke ps4dbg_WriteMemory, g_pid, ITEM_ADDR_LO, ITEM_ADDR_HI, ADDR bytesitemOrig, ITEM_SIZE
        invoke CheckDlgButton, hDlgArg, IDC_CHK_ITEM, BST_UNCHECKED
    .endif

    invoke ps4dbg_Disconnect
    mov g_connected, 0
    mov g_pid, 0
    invoke SetDlgItemText, hDlgArg, IDC_BTN_CONNECT, ADDR szBtnConnect
    invoke GetDlgItem, hDlgArg, IDC_EDIT_IP
    invoke EnableWindow, eax, TRUE
    invoke SetControlsEnabled, hDlgArg, FALSE
    invoke SetDlgItemText, hDlgArg, IDC_STATIC_STATUS, ADDR szDisconnected2
    ret
DoDisconnect ENDP

DlgProc proc hWin:DWORD,uMsg:DWORD,wParam:DWORD,lParam:DWORD
    LOCAL wID:DWORD
    LOCAL chkState:DWORD
    LOCAL hCtrl2:DWORD
    
	mov	eax,uMsg

	push hWin
	pop xWnd
	
	.if	eax==WM_INITDIALOG
	    DBG dbg_Dlg_Init
        mov eax, hWin
        mov g_hDlg, eax
		invoke LoadIcon,hInstance,200
		invoke SendMessage,xWnd,WM_SETICON,1,eax
		invoke SetWindowText,xWnd,addr WindowTitle
		invoke GetClientRect,xWnd,offset CubeRekt
		invoke CreateThread,0,0,offset CubeProc,0,0,offset ThreadId
		mov CubeThread,eax
		invoke SetThreadPriority,offset CubeThread,THREAD_PRIORITY_ABOVE_NORMAL
		invoke	DrawXXControlButtons,xWnd
        invoke SetDlgItemText, xWnd, IDC_EDIT_IP, ADDR szDefaultIP
        invoke SetDlgItemText, xWnd, IDC_EDIT_ORBS, ADDR szOrbsEmpty
        invoke SendDlgItemMessage, xWnd, IDC_EDIT_ORBS, 0C5h, 8, 0
        invoke SetControlsEnabled, xWnd, FALSE

        mov BYTE PTR sizeOriginal[0], 000h
        mov BYTE PTR sizeOriginal[1], 000h
        mov BYTE PTR sizeOriginal[2], 080h
        mov BYTE PTR sizeOriginal[3], 03Fh

        mov eax, SLIDER_MAX
        shl eax, 16
        or  eax, SLIDER_MIN
        invoke SendDlgItemMessage, xWnd, IDC_SLIDER_SIZE, TBM_SETRANGE, TRUE, eax
        invoke SendDlgItemMessage, xWnd, IDC_SLIDER_SIZE, TBM_SETPOS, TRUE, SLIDER_DEFAULT
        invoke GetDlgItem, xWnd, IDC_SLIDER_SIZE
        invoke EnableWindow, eax, FALSE
        invoke ApplySize, xWnd, SLIDER_DEFAULT

        mov BYTE PTR speedOrig[0], 000h
        mov BYTE PTR speedOrig[1], 000h
        mov BYTE PTR speedOrig[2], 080h
        mov BYTE PTR speedOrig[3], 03Fh

        mov eax, SLIDER_MAX
        shl eax, 16
        or  eax, SLIDER_MIN
        invoke SendDlgItemMessage, xWnd, IDC_SLIDER_SPEED, TBM_SETRANGE, TRUE, eax
        invoke SendDlgItemMessage, xWnd, IDC_SLIDER_SPEED, TBM_SETPOS, TRUE, SLIDER_DEFAULT
        invoke GetDlgItem, xWnd, IDC_SLIDER_SPEED
        invoke EnableWindow, eax, FALSE
        invoke ApplySpeed, xWnd, SLIDER_DEFAULT

    .elseif uMsg == WM_COMMAND
        mov eax, wParam
        and eax, 0FFFFh
        mov wID, eax

        .if wID == IDC_BTN_CONNECT
            DBG dbg_Dlg_CmdConnect
            .if g_connected == 1
                invoke DoDisconnect, xWnd
            .else
                invoke DoConnect, xWnd
            .endif

        .elseif wID == IDC_CHK_SIZE
           invoke IsDlgButtonChecked, xWnd, IDC_CHK_SIZE
            mov chkState, eax
            invoke GetDlgItem, xWnd, IDC_SLIDER_SIZE
            mov hCtrl2, eax
            .if chkState == BST_CHECKED
                invoke EnableWindow, hCtrl2, TRUE
                invoke SendDlgItemMessage, xWnd, IDC_SLIDER_SIZE, TBM_GETPOS, 0, 0
                invoke ApplySize, xWnd, eax
            .else
                invoke EnableWindow, hCtrl2, FALSE
                cmp g_pid, 0
                je  SizeRestore_Skip
                invoke ps4dbg_WriteMemory, g_pid, SIZE_ADDR_LO, SIZE_ADDR_HI, ADDR sizeOriginal, SIZE_BYTES
                invoke ps4dbg_Notify, 222, ADDR szNotifSizeOFF
SizeRestore_Skip:
            .endif

        .elseif wID == IDC_CHK_SPEED
            invoke IsDlgButtonChecked, xWnd, IDC_CHK_SPEED
            mov chkState, eax
            invoke GetDlgItem, xWnd, IDC_SLIDER_SPEED
            mov hCtrl2, eax
            .if chkState == BST_CHECKED
                invoke EnableWindow, hCtrl2, TRUE
                invoke SendDlgItemMessage, xWnd, IDC_SLIDER_SPEED, TBM_GETPOS, 0, 0
                invoke ApplySpeed, xWnd, eax
            .else
                invoke EnableWindow, hCtrl2, FALSE
                cmp g_pid, 0
                je  SpeedRestore_Skip
                invoke ps4dbg_WriteMemory, g_pid, SPEED_ADDR_LO, SPEED_ADDR_HI, ADDR speedOrig, 4
                invoke ps4dbg_Notify, 222, ADDR szNotifSpeedOFF
SpeedRestore_Skip:
            .endif

        .elseif wID == IDC_BTN_ORBS
            invoke SendOrbs, xWnd
        .elseif wID == IDC_BUTTON9010
            invoke SendMessage, xWnd, WM_CLOSE, 0, 0
        .elseif wID == IDC_CHK_ITEM
            invoke IsDlgButtonChecked, xWnd, IDC_CHK_ITEM
            mov chkState, eax
            .if chkState == BST_CHECKED
                invoke ps4dbg_WriteMemory, g_pid, ITEM_ADDR_LO, ITEM_ADDR_HI, ADDR bytesitemPatch, ITEM_SIZE
                invoke ps4dbg_Notify, 222, ADDR szNotifItemON
            .else
                invoke ps4dbg_WriteMemory, g_pid, ITEM_ADDR_LO, ITEM_ADDR_HI, ADDR bytesitemOrig, ITEM_SIZE
                invoke ps4dbg_Notify, 222, ADDR szNotifItemOFF
            .endif

        .elseif wID == IDC_CHK_MAGIC
            invoke IsDlgButtonChecked, xWnd, IDC_CHK_MAGIC
            mov chkState, eax
            .if chkState == BST_CHECKED
                invoke ps4dbg_WriteMemory, g_pid, MAGIC_ADDR_LO, MAGIC_ADDR_HI, ADDR bytesmagicPatch, MAGIC_SIZE
                invoke ps4dbg_Notify, 222, ADDR szNotifMagicON
            .else
                invoke ps4dbg_WriteMemory, g_pid, MAGIC_ADDR_LO, MAGIC_ADDR_HI, ADDR bytesmagicOrig, MAGIC_SIZE
                invoke ps4dbg_Notify, 222, ADDR szNotifMagicOFF
            .endif

        .elseif wID == IDC_CHK_INFHEALTH
            DBG dbg_Dlg_CmdCheck
            invoke IsDlgButtonChecked, xWnd, IDC_CHK_INFHEALTH
            mov chkState, eax
            invoke ToggleInfHealth, chkState
        .endif

    .elseif uMsg == WM_HSCROLL
        invoke GetDlgItem, xWnd, IDC_SLIDER_SIZE
        mov hCtrl2, eax
        mov eax, lParam
        cmp eax, hCtrl2
        jne HScroll_TrySpeed
        invoke SendMessage, hCtrl2, TBM_GETPOS, 0, 0
        invoke ApplySize, xWnd, eax
        jmp HScroll_Skip
HScroll_TrySpeed:
        invoke GetDlgItem, xWnd, IDC_SLIDER_SPEED
        mov hCtrl2, eax
        mov eax, lParam
        cmp eax, hCtrl2
        jne HScroll_Skip
        invoke SendMessage, hCtrl2, TBM_GETPOS, 0, 0
        invoke ApplySpeed, xWnd, eax
HScroll_Skip:
	.elseif eax==WM_CTLCOLORDLG
		mov eax,wParam
		invoke SetBkColor,eax,Black
		invoke GetStockObject,BLACK_BRUSH
		ret
	.elseif eax==WM_CTLCOLOREDIT || eax==WM_CTLCOLORSTATIC
		invoke SetBkMode,wParam,TRANSPARENT
		invoke SetBkColor,wParam,Black
		invoke SetTextColor,wParam,White
		invoke GetStockObject,BLACK_BRUSH
		ret
	.elseif eax==WM_LBUTTONDOWN
		invoke SendMessage,xWnd,WM_NCLBUTTONDOWN,HTCAPTION,0
	.elseif eax==WM_RBUTTONUP
		invoke SendMessage,xWnd,WM_CLOSE,0,0
	.elseif	eax==WM_CLOSE
		invoke DeleteObject,cubeDC
		invoke TerminateThread,CubeThread,0
        DBG dbg_Dlg_Close
        invoke IsDlgButtonChecked, xWnd, IDC_CHK_INFHEALTH
        .if eax == BST_CHECKED
            invoke ps4dbg_WriteMemory, g_pid, PATCH_ADDR_LO, PATCH_ADDR_HI, ADDR bytesOriginal, PATCH_SIZE
        .endif
        invoke IsDlgButtonChecked, xWnd, IDC_CHK_MAGIC
        .if eax == BST_CHECKED
            invoke ps4dbg_WriteMemory, g_pid, MAGIC_ADDR_LO, MAGIC_ADDR_HI, ADDR bytesmagicOrig, MAGIC_SIZE
        .endif
        invoke IsDlgButtonChecked, xWnd, IDC_CHK_ITEM
        .if eax == BST_CHECKED
            invoke ps4dbg_WriteMemory, g_pid, ITEM_ADDR_LO, ITEM_ADDR_HI, ADDR bytesitemOrig, ITEM_SIZE
        .endif
        invoke ps4dbg_Disconnect
		invoke EndDialog,xWnd,0
	.endif

	xor	eax,eax
	ret
	
DlgProc endp

; ------------------------------------------------------------
;  DrawXXControlButtons
;  OPTIMISE : szMSSansSerif en .data, plus de 14x mov byte
; ------------------------------------------------------------
DrawXXControlButtons Proc hWnd:HWND
LOCAL sButtonStructure:XXBUTTON, hSmallButtonFont:HFONT, hBtn:HWND

    invoke CreateFont, 8, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE, \
           DEFAULT_CHARSET, OUT_CHARACTER_PRECIS, CLIP_CHARACTER_PRECIS, \
           PROOF_QUALITY, FF_DONTCARE, ADDR szMSSansSerif
    mov hSmallButtonFont, eax

    invoke RtlZeroMemory, addr sButtonStructure, sizeof sButtonStructure

    invoke LoadCursor, NULL, IDC_HAND
    mov sButtonStructure.hCursor_hover, eax

    mov sButtonStructure.hover_clr,  White
    mov sButtonStructure.push_clr,   White
    mov sButtonStructure.normal_clr, White
    mov sButtonStructure.btn_prop,   08000000Fh

    invoke GetDlgItem, hWnd, IDC_BTN_CONNECT
    mov hBtn, eax
    invoke RedrawButton, hBtn, addr sButtonStructure

    mov sButtonStructure.push_clr,  0B0B0B0h
    mov sButtonStructure.btn_prop,  08000000Bh

    invoke GetDlgItem, hWnd, IDC_BTN_ORBS
    mov hBtn, eax
    invoke RedrawButton, hBtn, addr sButtonStructure

    invoke GetDlgItem, hWnd, IDC_BUTTON9010
    mov hBtn, eax
    invoke RedrawButton, hBtn, addr sButtonStructure

    mov eax, TRUE
    Ret
DrawXXControlButtons Endp


DoConnect PROC hDlgArg:DWORD
    LOCAL pidResult:DWORD
    LOCAL hCtrl:DWORD

    invoke GetDlgItemText, hDlgArg, IDC_EDIT_IP, ADDR szIPBuf, 32
    cmp eax, 0
    je  DoConnect_IPVide

    DBGP ADDR dbg_Conn_IPLu
    DBGP ADDR szIPBuf
    DBG dbg_Conn_TCPStart

    invoke ps4dbg_Connect, ADDR szIPBuf
    cmp eax, 0
    jne DoConnect_TCPFail

    DBG dbg_Conn_TCPOk
    DBG dbg_Conn_PIDSearch

    invoke ps4dbg_GetPID, ADDR szProcName
    mov pidResult, eax
    cmp eax, 0
    je  DoConnect_NoPID

    invoke SetDlgItemText, hDlgArg, IDC_STATIC_STATUS, ADDR szConnected
    invoke SetControlsEnabled, hDlgArg, TRUE
    invoke SetDlgItemText, hDlgArg, IDC_BTN_CONNECT, ADDR szBtnDisconnect
    invoke GetDlgItem, hDlgArg, IDC_EDIT_IP
    invoke EnableWindow, eax, FALSE
    mov g_connected, 1
    invoke ps4dbg_Notify, 222, ADDR szNotifConn
    DBG dbg_Conn_NotifOK
    ret

DoConnect_NoPID:
    DBG dbg_Conn_PIDNotFound
    invoke SetDlgItemText, hDlgArg, IDC_STATIC_STATUS, ADDR szNoProc
    ret

DoConnect_TCPFail:
    DBG dbg_Conn_TCPFail
    invoke SetDlgItemText, hDlgArg, IDC_STATIC_STATUS, ADDR szConnErr
    ret

DoConnect_IPVide:
    DBG dbg_Conn_IPVide
    invoke SetDlgItemText, hDlgArg, IDC_STATIC_STATUS, ADDR szConnErr
    ret
DoConnect ENDP

; ------------------------------------------------------------
;  _EnsureConnected
; ------------------------------------------------------------
_EnsureConnected PROC
    invoke ps4dbg_Disconnect
    invoke ps4dbg_Connect, ADDR szIPBuf
    ret
_EnsureConnected ENDP

; ------------------------------------------------------------
;  ToggleInfHealth
; ------------------------------------------------------------
ToggleInfHealth PROC bEnable:DWORD

    cmp g_pid, 0
    je  Toggle_NoPID

    .if bEnable == BST_CHECKED
        DBG dbg_Tog_Enable
        invoke _EnsureConnected
        cmp eax, 0
        jne Toggle_WriteFail
        invoke ps4dbg_WriteMemory, g_pid, PATCH_ADDR_LO, PATCH_ADDR_HI, ADDR bytesPatched, PATCH_SIZE
        cmp eax, 0
        jne Toggle_WriteFail
        DBG dbg_Tog_WriteOK
        invoke SetDlgItemText, g_xWnd, IDC_STATIC_STATUS, ADDR szStatusON
        invoke ps4dbg_Notify, 222, ADDR szNotifON
    .else
        DBG dbg_Tog_Disable
        invoke _EnsureConnected
        cmp eax, 0
        jne Toggle_WriteFail
        invoke ps4dbg_WriteMemory, g_pid, PATCH_ADDR_LO, PATCH_ADDR_HI, ADDR bytesOriginal, PATCH_SIZE
        cmp eax, 0
        jne Toggle_WriteFail
        DBG dbg_Tog_WriteOK
        invoke SetDlgItemText, g_xWnd, IDC_STATIC_STATUS, ADDR szStatusOFF
        invoke ps4dbg_Notify, 222, ADDR szNotifOFF
    .endif
    ret

Toggle_WriteFail:
    DBG dbg_Tog_WriteFail
    invoke SetDlgItemText, g_xWnd, IDC_STATIC_STATUS, ADDR szStatusFail
    ret

Toggle_NoPID:
    DBG dbg_Tog_NoPID
    ret
ToggleInfHealth ENDP

; ------------------------------------------------------------
;  ApplySize
; ------------------------------------------------------------
ApplySize PROC hDlgArg:DWORD, sliderPos:DWORD
    LOCAL fltBuf[4]:BYTE
    LOCAL part1:DWORD
    LOCAL part2:DWORD
    LOCAL lblBuf[8]:BYTE

    mov eax, sliderPos
    xor edx, edx
    mov ecx, 10
    div ecx
    mov part1, eax
    mov part2, edx

    mov eax, part1
    add eax, "0"
    mov BYTE PTR lblBuf[0], al
    mov BYTE PTR lblBuf[1], "."
    mov eax, part2
    add eax, "0"
    mov BYTE PTR lblBuf[2], al
    mov BYTE PTR lblBuf[3], "x"
    mov BYTE PTR lblBuf[4], 0

    invoke SetDlgItemText, hDlgArg, IDC_STATIC_SIZEVAL, ADDR lblBuf

    cmp g_pid, 0
    je  ApplySize_Done
    invoke IsDlgButtonChecked, hDlgArg, IDC_CHK_SIZE
    cmp eax, BST_CHECKED
    jne ApplySize_Done

    fild sliderPos
    fidiv ds:[szSizeDivisor]
    fstp DWORD PTR fltBuf[0]
    invoke ps4dbg_WriteMemory, g_pid, SIZE_ADDR_LO, SIZE_ADDR_HI, ADDR fltBuf, SIZE_BYTES

ApplySize_Done:
    ret
ApplySize ENDP

; ------------------------------------------------------------
;  ApplySpeed
; ------------------------------------------------------------
ApplySpeed PROC hDlgArg:DWORD, sliderPos:DWORD
    LOCAL fltBuf[4]:BYTE
    LOCAL part1:DWORD
    LOCAL part2:DWORD
    LOCAL lblBuf[8]:BYTE

    mov eax, sliderPos
    xor edx, edx
    mov ecx, 10
    div ecx
    mov part1, eax
    mov part2, edx

    cmp sliderPos, 100
    jne Speed_NotMax
    mov BYTE PTR lblBuf[0], "1"
    mov BYTE PTR lblBuf[1], "0"
    mov BYTE PTR lblBuf[2], "."
    mov BYTE PTR lblBuf[3], "0"
    mov BYTE PTR lblBuf[4], "x"
    mov BYTE PTR lblBuf[5], 0
    jmp Speed_SetLabel
Speed_NotMax:
    mov eax, part1
    add eax, "0"
    mov BYTE PTR lblBuf[0], al
    mov BYTE PTR lblBuf[1], "."
    mov eax, part2
    add eax, "0"
    mov BYTE PTR lblBuf[2], al
    mov BYTE PTR lblBuf[3], "x"
    mov BYTE PTR lblBuf[4], 0
Speed_SetLabel:
    invoke SetDlgItemText, hDlgArg, IDC_STATIC_SPEEDVAL, ADDR lblBuf

    cmp g_pid, 0
    je  ApplySpeed_Done
    invoke IsDlgButtonChecked, hDlgArg, IDC_CHK_SPEED
    cmp eax, BST_CHECKED
    jne ApplySpeed_Done

    fild sliderPos
    fidiv ds:[szSizeDivisor]
    fstp DWORD PTR fltBuf[0]
    invoke ps4dbg_WriteMemory, g_pid, SPEED_ADDR_LO, SPEED_ADDR_HI, ADDR fltBuf, 4

ApplySpeed_Done:
    ret
ApplySpeed ENDP

; ------------------------------------------------------------
;  SendOrbs
; ------------------------------------------------------------
SendOrbs PROC hDlgArg:DWORD
    LOCAL orbVal:DWORD
    LOCAL orbBuf[4]:BYTE

    cmp g_pid, 0
    je  SendOrbs_Done

    invoke GetDlgItemInt, hDlgArg, IDC_EDIT_ORBS, NULL, FALSE
    mov orbVal, eax

    fild orbVal
    fstp DWORD PTR orbBuf[0]

    invoke ps4dbg_WriteMemory, g_pid, ORBS_ADDR_LO, ORBS_ADDR_HI, ADDR orbBuf, 4
    invoke ps4dbg_Notify, 222, ADDR szNotifOrbs

SendOrbs_Done:
    ret
SendOrbs ENDP

; ------------------------------------------------------------
;  SetControlsEnabled
; ------------------------------------------------------------
SetControlsEnabled PROC hDlgArg:DWORD, bEnableArg:DWORD

    invoke GetDlgItem, hDlgArg, IDC_CHK_INFHEALTH
    invoke EnableWindow, eax, bEnableArg
    invoke GetDlgItem, hDlgArg, IDC_CHK_MAGIC
    invoke EnableWindow, eax, bEnableArg
    invoke GetDlgItem, hDlgArg, IDC_CHK_ITEM
    invoke EnableWindow, eax, bEnableArg

    invoke GetDlgItem, hDlgArg, IDC_EDIT_ORBS
    invoke EnableWindow, eax, bEnableArg
    invoke GetDlgItem, hDlgArg, IDC_BTN_ORBS
    invoke EnableWindow, eax, bEnableArg

    invoke GetDlgItem, hDlgArg, IDC_CHK_SIZE
    invoke EnableWindow, eax, bEnableArg
    .if bEnableArg == FALSE
        invoke GetDlgItem, hDlgArg, IDC_SLIDER_SIZE
        invoke EnableWindow, eax, FALSE
    .endif

    invoke GetDlgItem, hDlgArg, IDC_CHK_SPEED
    invoke EnableWindow, eax, bEnableArg
    .if bEnableArg == FALSE
        invoke GetDlgItem, hDlgArg, IDC_SLIDER_SPEED
        invoke EnableWindow, eax, FALSE
    .endif

    ret
SetControlsEnabled ENDP

end start
