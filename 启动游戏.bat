@echo off
rem 一键启动「烈阳守望」（KKWE Lua 引擎注入模式）
rem 黑屏排查：启动后若仍一片黑，把 E:\game\war3\war3chunjing\Warcraft III Frozen Throne\log\ 下最新的 log-*.log 发给 AI
"E:\game\war3\war3chunjing\Warcraft III Frozen Throne\war3.exe" -loadfile "C:\Users\Administrator\Downloads\魔兽变机器\AI框架1.4.16.1\map.w3x" -window -kkwe "E:\game\war3\WE\KKWE插件"
