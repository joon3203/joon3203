--!strict
--[[
	Net — 낭만월드 전용 RemoteEvent 이름.
	(공통 코어 리모트는 Core/Shared/Remotes.luau의 Remotes.Names)

	Request (C→S) action:
	  "Wear", kind("Uniform" | "Headband"), id("" = 벗기)
	  "ResetLook"                     원래 아바타로
	  "Status", text                  상태 메시지 (서버가 TextService로 필터)
	  "StatusPreset", key             미리 정한 상태 (Config.Game.NameTag.Presets, "" = 지우기)
	  "ShowFlag", bool                이름표 국기 표시
	  "LeaveRide"                     놀이기구에서 내리기 (출발 전만) / 대기열 빠지기

	Profile (S→C): { Outfit = { Uniform, Headband }, ShowFlag, Status, StatusPreset } 바뀔 때마다
	Notify  (S→C): key, args?   짧은 알림 (Strings 키)

	이름표 정보는 리모트가 아니라 Player Attribute로 모두에게 복제된다:
	  Park_Country ("KR"), Park_Lang ("ko"), Park_ShowFlag (bool), Park_Status (문장), Park_StatusPreset (키)
]]

local Net = {
	Request = "Park_Request",
	Profile = "Park_Profile",
	Notify = "Park_Notify",
}

Net.Attr = {
	Country = "Park_Country",
	Lang = "Park_Lang",
	ShowFlag = "Park_ShowFlag",
	Status = "Park_Status",
	StatusPreset = "Park_StatusPreset",
}

return Net
