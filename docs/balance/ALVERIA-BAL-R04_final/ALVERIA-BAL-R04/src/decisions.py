"""ラルクの決定（2026-12-25）。JSONの _meta とレポートがここを読む。数値は変えない。"""
SRC='2026-12-25 16:30 JST ラルクの回答'
PREMISES=[
 dict(text='盾が残っていても、特効武器で盾を1枚削ること自体は有効。SHIELD BREAK!!（全破壊）で、被ダメージ半減も特効無効も両方解除される',
      simulation='模擬戦の計算と同じ。13型×3章で、特効が効く692組を確かめ、違いは0。最後の1枚を割った一撃そのものは半減のままで、次の一撃から両方が解除されて×1.5になる'),
 dict(text='戦闘予測UIに「盾防御中（半減・特効無効）」を明記する',simulation='表示の決まりなので、模擬戦の対象外。未実装')]
APPROVED=[
 dict(item='中間案の3武器',values=dict(javelin=dict(might=4,hit=70),hand_axe=dict(might=5,hit=65),meteor=dict(might=8,hit=60,weight=18)),
      note='承認の文面は「中間案：手槍4／手斧5／メティオ8」で、威力だけが書かれている。命中と重さは比較表の中間案の値（メティオの命中60・重さ18は、同日14:09のラルクの文面にもある）',applied='稼働中の weapons.json には未反映。反映はラルクが行う'),
 dict(item='スキル＋装備の回避の合計は+15まで',note='森や砦などの地形回避は別枠で、そのまま足す',applied='Godotへの実装は未確認')]
CANDIDATE=[
 dict(item='妨害杖の命中式',note='表示命中 = 杖の命中 +（使い手の魔力 − 相手の魔防）×4、上限80・下限0。杖の命中5〜8とセット。Godotに実装するまで、敵に妨害杖は持たせない（ラルク了承）'),
 dict(item='ボスの新ルール2つ',note='盾は1戦闘で1人1枚まで／盾が残る間は被ダメージ半減・特効×3なし。Godotには未実装',confirmed_premises=PREMISES)]
def status(unapproved): return dict(source=SRC,approved=APPROVED,adoption_candidate=CANDIDATE,unapproved_proposal=unapproved,
    reading_note='回答には「敵・ボス・勢力設計もバッチリ」とあるが、個々の数値の正式承認とは書かれていないので、上の一覧より広げて読まない')
UNAPPROVED=dict(
 enemy=['このファイルの全部（型ごとの能力表、25章の想定、装備帯、敵の数と割合、章ごとの上限）'],
 boss=['ボスの能力とHPの表、盾の枚数（小3・章4・大5）、弱点、護衛、AI、「盾の構え」という名前［仮］'],
 fac=['このファイルの全部（10勢力と所属なしの兵種・AI・小隊、魔物6系統の能力と武器、対策の例）'])
APPROVAL=dict(
 enemy='このファイルの数値は、すべて未承認の提案。関係する決定は approval_status にまとめた',
 boss='boss_rules の2つの規則は採用候補（正式承認ではない）。能力・HP・盾の枚数などの数値は未承認の提案。くわしくは approval_status',
 fac='このファイルの数値は、すべて未承認の提案。関係する決定は approval_status にまとめた')
