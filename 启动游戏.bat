@echo off
rem 一键启动「烈阳守望」——与 tools/运行.lua 完全等价（KKWE 的 YDWEConfig 启动 + -src 热载脚本）
rem 热载模式：改 scripts/ 下代码后无需重新打包 map.w3x，直接再双击本脚本即可生效
rem 黑屏排查：若仍一片黑，把 E:\game\war3\war3chunjing\Warcraft III Frozen Throne\log\ 下最新的 log-*.log 发给 AI
"E:\game\war3\WE\KKWE插件\bin\YDWEConfig.exe" -launchwar3 -loadfile "C:\Users\Administrator\Downloads\魔兽变机器\AI框架1.4.16.1\map.w3x" -src "C:\Users\Administrator\Downloads\魔兽变机器\AI框架1.4.16.1\scripts"
