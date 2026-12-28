# Campaign Meta-Loop Engine

Godot 4.8 Standard 向けの独立した GDScript モジュール。状態と規則は `RefCounted` に閉じ、シーン、UI、既存戦闘スクリプトを参照しない。ファイルを読むのはマスターのロード時だけ。セーブは呼び出し側に JSON 文字列で渡す。

## 最小例

次の例は同梱の R03 参照データで、入隊、購入、昇格、レベルアップ、復元までを行う。クラス ID、武器系統、プルフ ID はこの例で使うデータに属する。

```gdscript
extends RefCounted

const Catalog := preload("res://scripts/campaign/campaign_catalog.gd")
const Campaign := preload("res://scripts/campaign/campaign_state.gd")
const Promotion := preload("res://scripts/campaign/campaign_promotion.gd")
const ROOT := "res://scripts/campaign/fixtures/r03/"

func example() -> String:
	var data := Catalog.new()
	if not data.load_files(ROOT + "classes_master.json", ROOT + "weapons_items_master.json"):
		push_error(data.error)
		return ""
	var game := Campaign.new(data, "fixed", 42, 10000)
	var unit := game.enlist("u1", "mercenary", "unique_skill", {
		"level": 15, "growth": {"hp": 60, "str": 45},
		"talents": ["sword"], "proficiency": {"sword": 6000}
	})
	if unit == null or not game.shop.buy("advanced_seal") or not game.change_class("u1", "hero"):
		return ""
	Promotion.train(unit, "sword", "hit")
	game.growth.award(unit, 105)
	var saved := game.serialize()
	var copy := Campaign.new(data)
	if not copy.restore(saved):
		return ""
	return copy.serialize()
```

## データの差し替え

`Catalog.load_files(兵種JSON, 装備JSON, 規則JSON)` の第2引数を省略すると [公式装備](../../data/weapons_items_master_official.json) を使う。第3引数の既定は [campaign_rules.json](campaign_rules.json)。パスは `res://`、`user://`、絶対パスを指定できる。同じ構造の辞書を渡す `configure(jobs, equipment, settings)` も使える。JSON の整数項目は GDScript の `int`、ID は `String`。変更時は新しい Catalog を作る。ロード後のマスターと登録済み状態は読み取り専用として扱い、変更には各操作 API を使う。

- 兵種側は `classes` と `skills`。各兵種の `growth_bonus` と `stat_caps` に成長能力のキーを揃える。非成長の移動力は `stat_caps.mov` を別途指定できる。指定がない R03 兵種の暫定上限は兵種の移動力＋`movement_cap_bonus`（1）。いずれも個人補正を加える。`base_stats` は移動力などの非成長項目も保持する。各兵種は `class_skill` と `mastery_skill` を参照し、後者の `mastery_count` が習得条件になる。
- 装備側は `weapons / accessories / items / combat_arts`。持ち物の ID は前3表で一意。`_meta.battle_rules` の `groups` が系統グループを表し、`rank_thresholds` と `max_items` があれば既定規則より優先する。名称、価格、威力、最大耐久、ランク条件は各行から読む。
- 昇格経路の相互参照、スキル種別、転職アイテム、系統・ランク、数値と在庫区分などの不整合でロードを失敗させる。件数はエンジンで固定しない。戦技はマスターの検証と参照が対象。
- [fixtures/r03](fixtures/r03/) は `docs/balance/ALVERIA-BAL-R03_final/ALVERIA-BAL-R03/` の2ファイルの参照コピー。原本は作業時点で Git 未追跡。R03 の提案値はテスト用で、製品の確定値にはしていない。

## 操作と単位

| 操作 | 挙動 |
| --- | --- |
| `Campaign.new(data, mode, seed, gold)` | モードは `random`（既定）か `fixed`。成長専用の乱数列を持つ。 |
| `enlist(id, job_id, personal_skill, spec)` | 成功時はユニット、失敗時は `null`。固有スキル ID はキャラ側が提供。個人初期値 `personal_base`、獲得量 `gains`、成長率 `growth`、上限補正 `cap_mod` は省略した能力を0とする。 |
| `growth.award(unit, exp)` | 各レベルの `level / gains / retried` を返す。100 EXP、Lv50 上限。ランダムでは上昇なしの場合のみ再抽選1回。固定は端数を `carry` に保持する。 |
| `unit.stats()` | 兵種基礎値＋個人初期値＋獲得量を、兵種上限＋個人補正で制限。転職時に基礎値を入れ替える。 |
| `Promotion.train(unit, family, action)` | `hit / counter / follow_up / miss / kill / art / staff`。内部の `proficiency` は実値の100倍の整数。例として C は 6000、才能ありの命中は +230。`points` は実値、`rank` は現兵種の上限を適用したランク。 |
| `game.use_booster(id, source, index)` | 本人の `"bag"` または `"convoy"` の0始まりの位置を指定。規則の `boosters` にある品だけを1回消費し、上限までの上昇分を `gains` に保存。上限到達時や離脱済みなら変更せず `false`。 |
| `game.change_class(id, target)` | 兵種の `promotes_to`、レベル、熟練、性別と解放条件を確認。上位への昇格は本人の袋、次に輸送隊からプルフを1回分消費する。 |
| `Promotion.practice(unit, valid_action)` | 戦闘側で有効と判定した行動ごとに1回。空回復などは false を渡す。 `equip(unit, ids)` で習得済み自由枠を一括変更。`unit.slots()` は固有、現兵種、自由3枠の順。 |
| `inventory.grant(id) / withdraw(unit, index) / deposit(unit, slot)` | 輸送隊への追加と出撃準備での出し入れ。添字は0始まり。アクセの預入は `Inventory.ACCESSORY`（−1）。所持枠と装備可否は独立し、`Promotion.can_equip(unit, weapon_id)` で判定する。 |
| `inventory.spend(unit, slot, cost)` | 確定済みの使用回数を減算。通常品は0で除去。専用武器とS神器は0で残り、`broken(item)` と `might(item)` が破損を反映。 |
| `shop.buy(id) / sell(index) / repair(index)` | 購入先、売却元、修理対象は輸送隊。売値は最後に一度だけ切り捨てる。売値0の品は保持。壊れた対象品だけを全快修理する。 |
| `game.clear_chapter(chapter, reward, bonus)` | 初回だけ順序付き履歴、報酬、在庫を更新。宝箱・ドロップ等は `shop.credit(金額)` と `inventory.grant(id)` を使う。 |
| `support.add(a, b, points) / unlock(a, b)` | 2人の ID を渡す。会話1回につき1段階解放。S は双方をロック。`bonus(a, b, distance)` は隣接か範囲を選択し、`total(id, {相手ID: 距離})` は対象者ごとに1回加算する。 |
| `game.fallen(id)` | 入隊時の `role` が `regular` ならロスト、`retreat` なら負傷離脱。どちらも全品回収。`critical` はゲームオーバーにする。 |

### 仕様の解釈と調整箇所

- 上級は Lv15〜20 を両端含む受付期間とした。Lv21 以降も下級のまま成長できる。最上級は Lv30 以上。下限は兵種ごとの `level_requirement`、上級の期限は `last_promotion_level`。熟練条件は `any_of_families`、`any_of`、全系統必須の辞書を扱う。系統グループは所属するいずれか1系統で満たす。
- 同段階の転職は同じ分岐元、明示経路、または個人の `branches` にある行き先に許可し、プルフを消費しない。特殊職は固定。`unlocks` に解放タグ、`talents` に才能系統を渡す。光闇排他は過去に習得した系統と才能も調べる。
- 初回昇格の HP・主要能力には兵種の `promotion_floor` で絶対値を指定できる。省略時は R03 模擬戦の候補式に従い、転職後の基礎値＋個人初期値＋四捨五入した期待上昇量−2 を用いる。途中入隊時は `expected`（100倍）を指定でき、省略分は入隊兵種での既経過レベル数から推定する。
- 支援の閾値、距離と効果、修理費、補充数は暫定値。規則 JSON の既定は C/B/A/S が 30/70/120/180、半径3、修理5,000、限定品は毎章1個まで補充。商品側の `repair_cost / stock / opens_after / restock_every` で個別に設定できる。開店条件と補充周期はクリア章数で数える。非売品の `shop: none` と価格0を優先し、プルフは参照関係から判別する。
- 専用武器は `personal: true`、所有者制限は `owner_id`。神器は S かつ `regalia: true`。フラグ省略時は分類または `broken_might` で R03 の神器の杖も認識する。`regalia: false` で明示的に除外できる。

## 保存・中断・再開

`serialize()` はバージョン1の正規化した JSON を返す。無効な状態では空文字列。乱数の seed と state は64ビットの十進文字列で保持し、能力値は同一マスターと個人値・獲得量から復元する。`restore(text)` は形式、マスターの照合値、全レコードを別インスタンスで検証し、成功時だけ入れ替える。復元後は `game.units[id]` などから参照を取り直す。異なるマスター・規則や未対応バージョンの自動移行は行わない。

[CampaignCheckpoint](campaign_checkpoint.gd) の `begin(game)` が出撃準備の控えを取り、`after_action(game, battle_save)` が毎回1つの `slot` を置換する。`resume(game, slot)` は戦闘側の保存文字列を返し、`retry(game)` は準備時点へ戻す。実際の行動通知、盤面の解釈、端末への書き込み、戦闘中の輸送隊アクセス制限は接続側の担当。既存の第1章や UI への接続は行っていない。

## 検証

2026-12-27、Windows、Godot 4.8 stable（6b1d9928d）、リポジトリ直下で実行。

```powershell
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --headless --path godot_project --script res://tests/run_campaign_tests.gd
& 'D:\tools\godot-4.8\Godot_v4.8-stable_win64_console.exe' --headless --path godot_project --script res://tests/run_tests.gd
```

| 対象 | ケース | チェック | 失敗 | エラー |
| --- | ---: | ---: | ---: | ---: |
| キャンペーン | 20 | 1,648 | 0 | 0 |
| 既存戦闘（作業前・作業後とも） | 47 | 1,989 | 0 | 0 |

R03 の105兵種・210スキル・149武器類・17アクセ・7道具・13戦技、独自マスターへの変更、成長乱数の消費位置、昇格、熟練、装備、売買、支援、離脱、両成長モードの JSON 完全一致と再開後の成長、中断とリトライ、不正セーブ拒否時の元状態維持を検証した。
