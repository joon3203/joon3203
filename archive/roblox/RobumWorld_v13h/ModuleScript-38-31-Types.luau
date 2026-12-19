--!strict
--[[
	Types — 공용 타입 정의 모음.

	PlayerData에 필드를 추가하면 DataService의 makeDefault()에도 기본값을 같이 추가한다.
	(기존 유저 데이터에는 로드할 때 기본값이 자동으로 채워진다.)
]]

export type PlayerData = {
	Version: number,
	Coins: number,
	Inventory: { [string]: boolean }, -- itemId -> 소유 여부
	Equipped: { [string]: string }, -- slot -> itemId
	Daily: { LastClaimDay: number, Streak: number },
	Weekly: { Week: number, Earned: number }, -- 주간 리더보드용
	Boosts: { [string]: number }, -- boostId -> 만료 시각(os.time)
	Receipts: { string }, -- 최근 처리한 개발자 상품 PurchaseId (중복 지급 방지)
	Stats: { TotalCoinsEarned: number, PlaySeconds: number },
	Game: { [string]: any }, -- 게임별 데이터 (Config.Core.Data.GameTemplate)
}

export type ShopItem = {
	Slot: string, -- 장착 칸 이름 (예: "Hat", "Apron")
	PriceCoins: number, -- 0이면 코인으로 살 수 없음 (Robux 상품으로만 지급)
}

export type ProductDef = {
	Id: number, -- Creator Dashboard의 개발자 상품 ID. 0 = 아직 안 만듦(버튼 숨김)
	Kind: string, -- "Coins" | "Item" | "Boost" | "Custom"
	Amount: number?, -- Coins
	ItemId: string?, -- Item
	BoostId: string?, -- Boost
	Minutes: number?, -- Boost
}

export type PassDef = {
	Id: number, -- 게임패스 ID. 0 = 아직 안 만듦(버튼 숨김)
	CoinBonus: number, -- 코인 보너스 (1.0 = +100% = 2배)
}

export type BoostDef = { CoinBonus: number }

export type RateLimit = { PerSecond: number, Burst: number }

export type CoreConfig = {
	Debug: {
		Verbose: boolean,
		ForceLanguage: string?, -- 테스트용: "ko"로 두면 무조건 한국어
	},
	Data: {
		StoreName: string, -- 출시 후 절대 바꾸지 말 것 (바꾸면 모든 유저 데이터가 초기화된 것처럼 보임)
		Version: number,
		AutosaveSeconds: number,
		MaxRetries: number,
		LockExpireSeconds: number,
		LockWaitSeconds: number,
		LockMaxWaits: number,
		StudioMemoryFallback: boolean,
		GameTemplate: { [string]: any },
		Migrate: ((data: { [string]: any }, fromVersion: number) -> ())?,
	},
	Currency: { MaxCoins: number },
	Shop: { Items: { [string]: ShopItem } },
	Monetization: {
		GamePasses: { [string]: PassDef },
		Products: { [string]: ProductDef },
	},
	Boosts: { [string]: BoostDef },
	Daily: { Rewards: { number } },
	Leaderboard: { WeeklyStoreName: string, TopCount: number, RefreshSeconds: number },
	RateLimits: { [string]: RateLimit },
}

export type StringTables = { [string]: { [string]: string } } -- [언어][키] = 문장
export type FormatArgs = { [string]: any }

return {}
