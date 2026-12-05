-- eSTUDIO 打印机管理
--
-- 本脚本只是界面外壳：收集用户输入 -> 拼出 estudioctl.sh 子命令 -> 展示结果。
-- 所有业务逻辑都在 estudioctl.sh（随 app 一起打包在 Contents/Resources）。

property ctlFile : "estudioctl.sh"

-- 执行 ctl；admin 为真时弹系统密码框。失败时把错误信息交给调用方
on ctlRaw(args, admin)
	set ctlPath to POSIX path of (path to resource ctlFile)
	set cmdStr to quoted form of ctlPath & " " & args
	if admin then
		return do shell script cmdStr with administrator privileges
	else
		return do shell script cmdStr
	end if
end ctlRaw

-- 出错时弹提示框并返回 ""（空串表示失败）
on ctl(args, admin)
	try
		return ctlRaw(args, admin)
	on error msg
		display dialog "操作失败：" & return & return & msg buttons {"好"} default button "好" with icon stop
		return ""
	end try
end ctl

on askText(prompt, def)
	set r to display dialog prompt default answer def buttons {"取消", "继续"} default button "继续" with title "eSTUDIO 打印机管理"
	if button returned of r is "取消" then return missing value
	return text returned of r
end askText

-- 二选一确认框。第一个按钮是回车默认选中的那个：
-- 可选操作（打测试页）和破坏性操作（删除/卸载）都把「更安全」的选项放第一位。
-- 返回用户实际点的按钮名。
on choose(prompt, defaultLabel, otherLabel)
	set r to display dialog prompt buttons {defaultLabel, otherLabel} default button defaultLabel with title "eSTUDIO 打印机管理"
	return button returned of r
end choose

on say(msg)
	display dialog msg buttons {"好"} default button "好" with title "eSTUDIO 打印机管理"
end say

-- 解析 `list` 输出（NAME<TAB>URI）为记录列表
on queueList()
	set raw to ctl("list", false)
	if raw is "" then return {}
	set out to {}
	repeat with ln in paragraphs of raw
		set s to ln as text
		if s is not "" then
			set t to offset of tab in s
			if t > 0 then
				set qname to text 1 thru (t - 1) of s
				set end of out to {qname:qname, quri:(text (t + 1) thru -1 of s), qlabel:(qname & "  —  " & text (t + 1) thru -1 of s)}
			else
				set end of out to {qname:s, quri:"", qlabel:s}
			end if
		end if
	end repeat
	return out
end queueList

-- 让用户挑一个本驱动创建队列；返回队列名，取消则返回 missing value
on pickQueue(prompt)
	set qs to queueList()
	if (count of qs) is 0 then
		say("尚未添加本驱动的打印机，请先「添加打印机」。")
		return missing value
	end if
	set labels to {}
	repeat with q in qs
		set end of labels to (qlabel of q)
	end repeat
	set sel to choose from list labels with prompt prompt with title "eSTUDIO 打印机管理"
	if sel is false then return missing value
	set chosen to item 1 of sel
	repeat with q in qs
		if (qlabel of q) is chosen then return (qname of q)
	end repeat
	return missing value
end pickQueue

on addPrinter()
	set qname to askText("队列名（字母、数字、下划线、连字符；默认 eSTUDIO2803AM）：", "eSTUDIO2803AM")
	if qname is missing value then return
	if qname is "" then
		say("队列名不能为空。")
		return
	end if

	set addr to askText("打印机 IP 或主机名（可带端口，如 192.0.2.10 或 192.0.2.10:9100）：", "")
	if addr is missing value then return
	if addr is "" then
		say("IP / 主机名不能为空。")
		return
	end if

	set cmdStr to "add " & quoted form of qname & " " & quoted form of addr
	if choose("把 " & qname & " 设为默认打印机？", "设为默认", "不设为默认") is "设为默认" then set cmdStr to cmdStr & " --default"
	-- 打印测试页是可选的，默认不打
	if choose("添加后立即打印测试页？", "不打印", "打印测试页") is "打印测试页" then set cmdStr to cmdStr & " --test"

	set r to ctl(cmdStr, true)
	if r is not "" then say(r)
end addPrinter

on setPort()
	set qname to pickQueue("选择要修改端口的打印机：")
	if qname is missing value then return
	set addr to askText("新的 IP 或主机名（" & qname & "）：", "")
	if addr is missing value or addr is "" then return
	set r to ctl("set-port " & quoted form of qname & " " & quoted form of addr, true)
	if r is not "" then say(r)
end setPort

on testPage()
	set qname to pickQueue("选择要打印测试页的打印机：")
	if qname is missing value then return
	set r to ctl("testpage " & quoted form of qname, false)
	if r is not "" then say(r)
end testPage

-- 把 get-options 的 KEY=VALUE 输出解析成 AppleScript record
on parseOptions(raw)
	set opts to {PageSize:"", InputSlot:"", MediaType:"", Duplex:"", TonerSave:"", Smoothing:""}
	repeat with ln in paragraphs of raw
		set s to ln as text
		if s is not "" then
			set p to offset of "=" in s
			if p > 0 then
				set k to text 1 thru (p - 1) of s
				set v to text (p + 1) thru -1 of s
				if k is "PageSize" then set PageSize of opts to v
				if k is "InputSlot" then set InputSlot of opts to v
				if k is "MediaType" then set MediaType of opts to v
				if k is "Duplex" then set Duplex of opts to v
				if k is "TonerSave" then set TonerSave of opts to v
				if k is "Smoothing" then set Smoothing of opts to v
			end if
		end if
	end repeat
	return opts
end parseOptions

-- 用 choose from list 让用户从白名单里选，当前值放在首位并标注
on pickOption(label, choices, current)
	set tagged to {}
	repeat with c in choices
		if (c as text) is current then
			set end of tagged to ((c as text) & "  (当前)")
		else
			set end of tagged to (c as text)
		end if
	end repeat
	set sel to choose from list tagged with prompt label with title "打印设置"
	if sel is false then return missing value
	set chosen to item 1 of sel as text
	if chosen ends with "  (当前)" then return current
	return chosen
end pickOption

-- 一次性展示 5 个选项的表单，保存后写入 lpoptions（用户级，无需管理员密码）
on printSettings()
	set qname to pickQueue("选择要设置的打印机：")
	if qname is missing value then return
	set raw to ctl("get-options " & quoted form of qname, false)
	if raw is "" then return
	set opts to parseOptions(raw)

	set pageSize to pickOption("纸张尺寸", {"A4", "A5", "A3", "B4", "B5", "Letter", "Legal", "Tabloid", "Statement", "FanFoldGermanLegal", "Env10", "EnvDL", "EnvC5", "EnvMonarch", "Postcard", "8.5x8.5"}, PageSize of opts)
	if pageSize is missing value then return
	set inputSlot to pickOption("介质来源（纸盒）", {"Auto", "Tray1", "Tray2", "Bypass"}, InputSlot of opts)
	if inputSlot is missing value then return
	set mediaType to pickOption("介质类型", {"Plain", "Thin", "Thick", "Envelope", "Transparency", "Recycle"}, MediaType of opts)
	if mediaType is missing value then return
	set duplexNames to {"单面", "双面（长边装订）", "双面（短边装订）"}
	set curDuplex to Duplex of opts
	if curDuplex is "DuplexNoTumble" then
		set curDuplexName to item 2 of duplexNames
	else if curDuplex is "DuplexTumble" then
		set curDuplexName to item 3 of duplexNames
	else
		set curDuplexName to item 1 of duplexNames
	end if
	set duplexName to pickOption("双面打印", duplexNames, curDuplexName)
	if duplexName is missing value then return
	if duplexName is item 2 of duplexNames then
		set duplex to "DuplexNoTumble"
	else if duplexName is item 3 of duplexNames then
		set duplex to "DuplexTumble"
	else
		set duplex to "None"
	end if

	set tonerSave to pickOption("省墨模式", {"False", "True"}, TonerSave of opts)
	if tonerSave is missing value then return
	set smoothing to pickOption("平滑处理", {"False", "True"}, Smoothing of opts)
	if smoothing is missing value then return

	set body to "打印机：" & qname & return & return & ¬
		"纸张：" & pageSize & return & ¬
		"纸盒：" & inputSlot & return & ¬
		"介质：" & mediaType & return & ¬
		"双面：" & duplexName & return & ¬
		"省墨：" & tonerSave & return & ¬
		"平滑：" & smoothing
	if choose(body, "保存设置", "取消") is not "保存设置" then return

	set args to "set-options " & quoted form of qname
	-- 整个 KEY=VALUE 一起加引号，CLI 才能把它当一个参数正确拆开
	set args to args & " " & (quoted form of ("PageSize=" & (pageSize as text)))
	set args to args & " " & (quoted form of ("InputSlot=" & (inputSlot as text)))
	set args to args & " " & (quoted form of ("MediaType=" & (mediaType as text)))
	set args to args & " " & (quoted form of ("Duplex=" & duplex))
	set args to args & " " & (quoted form of ("TonerSave=" & (tonerSave as text)))
	set args to args & " " & (quoted form of ("Smoothing=" & (smoothing as text)))
	set r to ctl(args, false)
	if r is not "" then say(r)
end printSettings

on removePrinter()
	set qname to pickQueue("选择要删除的打印机：")
	if qname is missing value then return
	if choose("删除打印机「" & qname & "」？它的打印队列与配置文件都会一并删除。", "不删除", "删除") is not "删除" then return
	set r to ctl("remove " & quoted form of qname, true)
	if r is not "" then say(r)
end removePrinter

on uninstallDriver()
	if choose("卸载驱动？这会从系统移除 filter 与 PPD，卸载后本驱动创建的打印机将无法打印。", "不卸载", "卸载驱动") is not "卸载驱动" then return
	set cmdStr to "uninstall-driver"
	if choose("同时删除本驱动创建的所有打印机？", "保留打印机", "一并删除") is "一并删除" then set cmdStr to cmdStr & " --remove-queues"
	set r to ctl(cmdStr, true)
	if r is not "" then say(r)
end uninstallDriver

on showStatus()
	if ctl("status", false) is "installed" then
		set sText to "已安装"
	else
		set sText to "未安装"
	end if
	set qs to queueList()
	set body to "驱动：" & sText & return & "打印机：" & (count of qs) & " 台"
	if (count of qs) is 0 then
		set body to body & "（可用「添加打印机」添加）"
	else
		repeat with q in qs
			set body to body & return & "  •  " & (qlabel of q)
		end repeat
	end if
	say(body)
end showStatus

on run
	if ctl("status", false) is not "installed" then
		if choose("驱动尚未安装。现在安装？需要管理员密码。", "安装驱动", "退出") is not "安装驱动" then return
		set r to ctl("install-driver", true)
		if r is "" then return
		say(r)
	else
		say("eSTUDIO 打印机管理就绪。" & return & return & "请选择要执行的操作。")
	end if

	repeat
		set choice to choose from list {"添加打印机", "打印设置", "设置端口", "打印测试页", "删除打印机", "查看状态", "卸载驱动", "退出"} with prompt "eSTUDIO 打印机管理" with title "eSTUDIO 打印机管理"
		if choice is false then exit repeat
		set c to item 1 of choice
		if c is "添加打印机" then
			addPrinter()
		else if c is "打印设置" then
			printSettings()
		else if c is "设置端口" then
			setPort()
		else if c is "打印测试页" then
			testPage()
		else if c is "删除打印机" then
			removePrinter()
		else if c is "查看状态" then
			showStatus()
		else if c is "卸载驱动" then
			uninstallDriver()
		else
			exit repeat
		end if
	end repeat
end run
