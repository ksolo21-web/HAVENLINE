extends RefCounted

const AXE_HEADING := -.08
const PICK_HEADING := -.48
## Two rigged palms follow the same physical shaft from wind-up through recoil.
const AXE_GRIPS := [Vector3(0.095345, -0.141783, 0.008165), Vector3(0.404806, -0.689881, 0.000778)] # projected onto the survivor tool haft
const PICK_GRIPS := [Vector3(-0.133493, 0.002490, 0.003217), Vector3(0.116508, -0.507983, 0.038783)] # projected onto the survivor tool haft
const AXE_GLOVES := [Vector3(-.018, -.037, -.033), Vector3(.036, .035, .024)]
const PICK_GLOVES := [Vector3(-.020, -.037, -.030), Vector3(.032, .033, .025)]
## Left elbow, left glove roll, right elbow and right glove roll per key.
const AXE_HAND_TIMES := [0.0000000, 0.0967742, 0.1827957, 0.2795699, 0.3763441, 0.4731183, 0.5698925, 0.6559140, 0.7526882, 0.8279570, 0.8602151, 0.8924731, 0.9462366, 1.0000000]
const AXE_HANDS := [
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.3250),
	Vector4(-0.9375, -0.1625, -0.2824, -0.4929),
	Vector4(-0.6601, -0.0274, -0.1313, 0.1066),
	Vector4(-0.3677, -0.1351, -0.2741, 0.5124),
	Vector4(-0.3750, -0.4875, 0.0253, -0.0757),
	Vector4(-0.6579, -0.4881, -0.1051, -0.5656),
	Vector4(-0.8536, -0.3739, -0.1875, -0.3250),
	Vector4(-0.9375, -0.3250, -0.1875, -0.3250),
	Vector4(-0.9375, -0.3250, -0.1875, -0.3250),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
]

const PICK_HAND_TIMES := [0.0000000, 0.0967742, 0.1827957, 0.2795699, 0.3763441, 0.4731183, 0.5698925, 0.6559140, 0.7526882, 0.8602151, 0.9462366, 1.0000000]
const PICK_HANDS := [
	Vector4(-0.9375, -0.1625, 0.1875, -1.1375),
	Vector4(-0.9375, 0.0000, 0.1875, -1.1375),
	Vector4(-1.1250, 0.0000, 0.3750, -0.6500),
	Vector4(-1.1250, 0.0000, 0.3750, -0.8125),
	Vector4(-0.9375, 0.0000, 0.5625, -0.9750),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.9375, -0.1625, 0.5625, -0.9750),
	Vector4(-0.9375, -0.3250, 0.1875, -1.1375),
	Vector4(-0.9375, -0.1625, 0.1875, -1.1375),
]

const AXE_REAR_GRIP := [
	[0.00000000, Vector3(0.06314160, -0.00336370, 0.08197850), Vector3(-0.42356490, -2.37166960, 0.00000000)],
	[0.04838710, Vector3(0.04646100, 0.01855980, 0.08691510), Vector3(0.26449860, -2.40703070, 0.00000000)],
	[0.09139780, Vector3(0.04537060, 0.01537660, 0.08887940), Vector3(0.16703000, -2.44544590, 0.00000000)],
	[0.17204300, Vector3(0.04406250, 0.00938330, 0.09204140), Vector3(-0.01528140, -2.51324910, -0.00000000)],
	[0.28494620, Vector3(0.05916890, 0.00781600, 0.08174380), Vector3(-0.03798170, -2.43711870, -0.00000040)],
	[0.37096770, Vector3(0.06744900, 0.00851760, 0.07625380), Vector3(-0.13039410, -2.09951980, -0.02524280)],
	[0.38172040, Vector3(0.06848400, 0.00860530, 0.07556750), Vector3(-0.14194580, -2.05731920, -0.02839820)],
	[0.38709680, Vector3(0.07086230, 0.00632130, 0.07333560), Vector3(-0.19564680, -2.33897670, -0.04956360)],
	[0.39247310, Vector3(0.07941970, -0.01499340, 0.06257090), Vector3(-0.39233910, -2.30040050, -0.07956750)],
	[0.39386470, Vector3(0.07676860, -0.01519370, 0.06647850), Vector3(-0.40027510, -2.06236530, -0.08452380)],
	[0.39484480, Vector3(0.07490130, -0.01533480, 0.06923090), Vector3(-0.40586500, -1.89470190, -0.08801480)],
	[0.39533490, Vector3(0.07599020, -0.01556620, 0.06836590), Vector3(-0.50609720, -1.89901170, -0.10105180)],
	[0.39582500, Vector3(0.07603490, -0.01559580, 0.06830230), Vector3(-0.49027010, -1.90536620, -0.09996970)],
	[0.39631510, Vector3(0.07104460, -0.01577280, 0.07523190), Vector3(-0.42343680, -1.46829710, -0.10180560)],
	[0.39680520, Vector3(0.07116660, -0.01561700, 0.07473570), Vector3(-0.41704470, -1.55937510, -0.09499680)],
	[0.39778530, Vector3(0.06929920, -0.01575810, 0.07748810), Vector3(-0.42263450, -1.39171170, -0.09848780)],
	[0.39784950, Vector3(0.06917700, -0.01576730, 0.07766830), Vector3(-0.42300040, -1.38073700, -0.09871630)],
	[0.40322580, Vector3(0.06462420, -0.01596490, 0.08297940), Vector3(-0.50250480, -1.01505700, -0.07249130)],
	[0.40860220, Vector3(0.07193920, -0.01083480, 0.07551000), Vector3(-0.36342340, -1.23717470, -0.11436670)],
	[0.43010750, Vector3(0.07320440, -0.00910910, 0.07497870), Vector3(-0.48042420, -1.12319170, -0.12319260)],
	[0.46236560, Vector3(0.06826280, -0.00591910, 0.08070850), Vector3(-0.53555130, -0.75343130, -0.11897130)],
	[0.46514050, Vector3(0.06789550, -0.00347310, 0.08053330), Vector3(-0.54076910, -0.71819580, -0.12427860)],
	[0.47201310, Vector3(0.06698570, 0.00258490, 0.08147580), Vector3(-0.55369190, -0.63092940, -0.13742300)],
	[0.47217883, Vector3(0.06696376, 0.00273099, 0.08158903), Vector3(-0.55400356, -0.62882485, -0.13774000)],
	[0.47291446, Vector3(0.06686638, 0.00337942, 0.08454257), Vector3(-0.55538689, -0.61948361, -0.13914702)],
	[0.47311830, Vector3(0.06683940, 0.00355910, 0.08494534), Vector3(-0.55577020, -0.61689520, -0.13953690)],
	[0.47365009, Vector3(0.06385761, -0.00701337, 0.09117248), Vector3(-0.59425005, -0.52324236, -0.05717939)],
	[0.47393070, Vector3(0.06228420, -0.01259220, 0.09363829), Vector3(-0.61455490, -0.47382410, -0.01372140)],
	[0.47464467, Vector3(0.06263208, -0.01322643, 0.09261512), Vector3(-0.61219133, -0.47789507, -0.01392277)],
	[0.47523620, Vector3(0.06292030, -0.01375190, 0.09120292), Vector3(-0.61023310, -0.48126790, -0.01408960)],
	[0.47579895, Vector3(0.06271529, -0.01355202, 0.09028384), Vector3(-0.61023310, -0.47034040, -0.01071696)],
	[0.47654170, Vector3(0.06244470, -0.01328820, 0.08929840), Vector3(-0.61023310, -0.45591780, -0.00626560)],
	[0.47718423, Vector3(0.06184052, -0.01191479, 0.08834047), Vector3(-0.60825305, -0.45428121, -0.01539083)],
	[0.47784710, Vector3(0.06121720, -0.01049790, 0.08804407), Vector3(-0.60621030, -0.45259280, -0.02480500)],
	[0.47849460, Vector3(0.06044740, -0.01242260, 0.08874966), Vector3(-0.61311660, -0.43009650, -0.00909590)],
	[0.48165610, Vector3(0.05373910, -0.01020930, 0.09255170), Vector3(-0.59212490, -0.35501530, -0.01100260)],
	[0.48387100, Vector3(0.04903940, -0.00865870, 0.09538320), Vector3(-0.57741870, -0.30241530, -0.01233840)],
	[0.48471040, Vector3(0.05224730, -0.00801750, 0.09427010), Vector3(-0.57785760, -0.30068070, -0.00198520)],
	[0.48559740, Vector3(0.05279310, -0.00718330, 0.09332610), Vector3(-0.59457080, -0.30242180, -0.00377230)],
	[0.48648450, Vector3(0.05395375, -0.00761393, 0.09367310), Vector3(-0.58778766, -0.31410348, -0.00588945)],
	[0.48682885, Vector3(0.05393945, -0.00782612, 0.09360300), Vector3(-0.58905782, -0.31255014, -0.00568052)],
	[0.48737150, Vector3(0.05369904, -0.00883474, 0.09356476), Vector3(-0.59186913, -0.30676399, -0.00579313)],
	[0.48769655, Vector3(0.05252670, -0.00848238, 0.09411573), Vector3(-0.62807884, -0.28913901, -0.00972074)],
	[0.48825850, Vector3(0.05030405, -0.00847948, 0.09513320), Vector3(-0.69140649, -0.25566706, -0.01690813)],
	[0.48832251, Vector3(0.05111022, -0.00835990, 0.09458868), Vector3(-0.68040450, -0.26790470, -0.02506666)],
	[0.48865617, Vector3(0.05524109, -0.00795757, 0.09177394), Vector3(-0.62332051, -0.33060078, -0.06773905)],
	[0.48898982, Vector3(0.05974400, -0.00640390, 0.08883585), Vector3(-0.56485387, -0.39899733, -0.10965692)],
	[0.48914560, Vector3(0.06189106, -0.00553999, 0.08744929), Vector3(-0.53739104, -0.43161572, -0.12913642)],
	[0.48924730, Vector3(0.06302854, 0.01259070, 0.07956698), Vector3(-0.59232629, -0.38641541, -0.17378379)],
	[0.49013935, Vector3(0.06321297, 0.01323965, 0.07952567), Vector3(-0.59352372, -0.38459004, -0.17347597)],
	[0.49165310, Vector3(0.06351873, 0.01431852, 0.07945798), Vector3(-0.59558253, -0.38138185, -0.17296828)],
	[0.49211353, Vector3(0.06361173, 0.01464669, 0.07943740), Vector3(-0.59620876, -0.38040603, -0.17281384)],
	[0.49437060, Vector3(0.06397636, 0.01597283, 0.07936680), Vector3(-0.59961792, -0.37422351, -0.17224195)],
	[0.49472010, Vector3(0.06403283, 0.01617818, 0.07935586), Vector3(-0.60014580, -0.37326618, -0.17215339)],
	[0.49819150, Vector3(0.06421598, 0.01704909, 0.07937245), Vector3(-0.60679259, -0.35797061, -0.17203979)],
	[0.49939037, Vector3(0.06427922, 0.01734983, 0.07937817), Vector3(-0.60908808, -0.35268828, -0.17200056)],
	[0.51019770, Vector3(0.06411680, 0.01779420, 0.07967260), Vector3(-0.63250320, -0.29384710, -0.17313240)],
	[0.55913980, Vector3(0.06274430, 0.01783570, 0.08121730), Vector3(-0.74090910, -0.01761700, -0.17955000)],
	[0.63978490, Vector3(0.06066640, 0.01739580, 0.08361300), Vector3(-0.85926940, 0.31715140, -0.18180890)],
	[0.71505380, Vector3(0.06050070, 0.01776070, 0.08393590), Vector3(-0.35047440, -0.09555820, -0.17969960)],
	[0.77956990, Vector3(0.06107930, -0.00350550, 0.09082970), Vector3(-0.15092070, -0.51088370, -0.10693460)],
	[0.79569890, Vector3(0.06107930, -0.00350550, 0.09082970), Vector3(-0.15092100, -0.51088450, -0.10693460)],
	[0.81182800, Vector3(0.06271560, -0.00174460, 0.08798940), Vector3(-0.33645890, -1.01135830, -0.12281950)],
	[0.82258060, Vector3(0.06438630, -0.01569060, 0.08411300), Vector3(-0.47567420, -0.94525020, -0.06989680)],
	[0.82795700, Vector3(0.06438630, -0.01536690, 0.08411300), Vector3(-0.47567420, -0.96701620, -0.06989680)],
	[0.83016130, Vector3(0.06421310, -0.01560110, 0.08460300), Vector3(-0.46709200, -0.96036010, -0.06666800)],
	[0.83333330, Vector3(0.06396390, -0.01593810, 0.08530820), Vector3(-0.45474200, -0.95078180, -0.06202160)],
	[0.83362930, Vector3(0.06400570, -0.01509130, 0.08524300), Vector3(-0.45028180, -0.99333970, -0.06387790)],
	[0.83422510, Vector3(0.06408970, -0.01338710, 0.08511170), Vector3(-0.44130550, -1.07898800, -0.06761370)],
	[0.83482080, Vector3(0.06449090, -0.01539310, 0.08458500), Vector3(-0.46782310, -1.14082620, -0.07797100)],
	[0.83541650, Vector3(0.06428990, -0.01564720, 0.08440440), Vector3(-0.47149150, -1.08211140, -0.07267090)],
	[0.83601230, Vector3(0.06428990, -0.01564720, 0.08440440), Vector3(-0.47149150, -1.10593290, -0.07267090)],
	[0.83660800, Vector3(0.06435921, -0.01578417, 0.08286588), Vector3(-0.44306776, -1.26745830, -0.08556867)],
	[0.83673410, Vector3(0.06430651, -0.01575298, 0.08288863), Vector3(-0.44191654, -1.27085026, -0.08757866)],
	[0.83689221, Vector3(0.06409180, -0.01562589, 0.08298132), Vector3(-0.43722597, -1.27848556, -0.09576814)],
	[0.83705032, Vector3(0.06379850, -0.01545229, 0.08310794), Vector3(-0.43081855, -1.28790924, -0.10695519)],
	[0.83720380, Vector3(0.06351378, -0.01528376, 0.08323085), Vector3(-0.42459870, -1.29705705, -0.11781473)],
	[0.83720843, Vector3(0.06352259, -0.01520162, 0.08321228), Vector3(-0.42458564, -1.30141435, -0.11810508)],
	[0.83736654, Vector3(0.06390201, -0.01244226, 0.08254383), Vector3(-0.42585640, -1.44846559, -0.12502561)],
	[0.83752465, Vector3(0.06441756, -0.00976347, 0.08181663), Vector3(-0.43010085, -1.59241926, -0.12675421)],
	[0.83768276, Vector3(0.06509028, -0.00717771, 0.08102156), Vector3(-0.43777903, -1.73279615, -0.12248769)],
	[0.83779950, Vector3(0.06568752, -0.00532793, 0.08039111), Vector3(-0.44564418, -1.83416070, -0.11550375)],
	[0.83784086, Vector3(0.06560862, -0.00505404, 0.08065885), Vector3(-0.44078807, -1.82355617, -0.11433072)],
	[0.83799897, Vector3(0.06538561, -0.00405364, 0.08164834), Vector3(-0.42394312, -1.78123345, -0.10684942)],
	[0.83815708, Vector3(0.06516260, -0.00305324, 0.08263782), Vector3(-0.40709816, -1.73891073, -0.09936811)],
	[0.83831519, Vector3(0.06486101, -0.00200632, 0.08366123), Vector3(-0.38853634, -1.69837639, -0.09488437)],
	[0.83839530, Vector3(0.06461180, -0.00141882, 0.08422138), Vector3(-0.37702580, -1.68003234, -0.09628922)],
	[0.83870970, Vector3(0.06470485, -0.00054811, 0.08413108), Vector3(-0.37335066, -1.72413151, -0.09640566)],
	[0.84210640, Vector3(0.06003770, 0.01136830, 0.08379280), Vector3(-0.17981930, -1.75629080, -0.07279280)],
	[0.84408600, Vector3(0.05730740, 0.01831920, 0.08360000), Vector3(-0.06680630, -1.77526590, -0.05942140)],
	[0.88709680, Vector3(0.05540910, 0.01865430, 0.08336800), Vector3(-0.08424030, -2.46276670, -0.00003410)],
	[0.95161290, Vector3(0.05107960, 0.02088820, 0.08398310), Vector3(0.18509460, -2.40330680, -0.00001460)],
	[0.97311830, Vector3(0.04956440, 0.02160650, 0.08411820), Vector3(0.27360900, -2.38151190, -0.00026020)],
	[0.98387100, Vector3(0.06314160, -0.00336370, 0.08197850), Vector3(-0.42356490, -2.37166960, 0.00000000)],
	[1.00000000, Vector3(0.06314160, -0.00336370, 0.08197850), Vector3(-0.42356490, -2.37166960, 0.00000000)],
]

const PICK_REAR_GRIP := [
	[0.0000000, Vector3(0.0541697, 0.0044690, 0.0942321), Vector3(-0.0841202, -2.6494259, -0.0634465)],
	[0.0322581, Vector3(0.0542270, 0.0044632, 0.0941959), Vector3(-0.1144845, -2.6494516, -0.0601942)],
	[0.0591398, Vector3(0.0591585, -0.0054859, 0.0867634), Vector3(-0.0974038, -2.7032881, -0.0467123)],
	[0.0967742, Vector3(0.0623000, -0.0075953, 0.0849850), Vector3(-0.1524272, -2.7159260, -0.0361264)],
	[0.1290323, Vector3(0.0626816, -0.0047525, 0.0876865), Vector3(-0.2089272, -2.6919197, -0.0336461)],
	[0.1720430, Vector3(0.0544798, 0.0044345, 0.0940433), Vector3(-0.2684040, -2.6476246, -0.0452479)],
	[0.2849462, Vector3(0.0537722, 0.0044327, 0.0946365), Vector3(-0.3124546, -2.6065660, -0.0728679)],
	[0.3602151, Vector3(0.0533004, 0.0044315, 0.0950320), Vector3(-0.3418216, -2.5791935, -0.0912813)],
	[0.4946237, Vector3(0.0539199, 0.0052651, 0.0945244), Vector3(-0.0818798, -2.4550291, -0.1280034)],
	[0.6344086, Vector3(0.0521790, 0.0068296, 0.0940871), Vector3(0.1964923, -2.3749357, -0.0124145)],
	[0.6720430, Vector3(0.0528128, 0.0062380, 0.0940258), Vector3(0.1376545, -2.3707879, -0.0360231)],
	[0.6935484, Vector3(0.0611315, -0.0129898, 0.0826510), Vector3(0.1504755, -2.4569451, -0.0364524)],
	[0.7204301, Vector3(0.0628462, -0.0093996, 0.0844009), Vector3(0.0977115, -2.4094111, -0.0512409)],
	[0.7473118, Vector3(0.0642115, -0.0114042, 0.0851054), Vector3(-0.0359571, -2.4008574, -0.0761507)],
	[0.7849462, Vector3(0.0544166, 0.0046752, 0.0939355), Vector3(-0.0617726, -2.4013414, -0.0911336)],
	[0.8817204, Vector3(0.0542601, 0.0044261, 0.0943389), Vector3(-0.3505526, -2.6486570, -0.0575489)],
	[0.9623656, Vector3(0.0541906, 0.0044561, 0.0942710), Vector3(-0.1647535, -2.6491778, -0.0620135)],
	[1.0000000, Vector3(0.0541697, 0.0044690, 0.0942321), Vector3(-0.0841202, -2.6494259, -0.0634465)],
]

static func _rear_grasp(progress: float, mining: bool) -> Array:
	var curve := PICK_REAR_GRIP if mining else AXE_REAR_GRIP
	var index := 0
	while index + 2 < curve.size() and progress > curve[index + 1][0]:
		index += 1
	var blend := inverse_lerp(curve[index][0], curve[index + 1][0], progress)
	var anchor: Vector3 = curve[index][1].lerp(curve[index + 1][1], blend)
	var joint: Vector3 = curve[index][2].lerp(curve[index + 1][2], blend)
	return [anchor, joint]

const AXE_TIMING := [
	Vector2(0.00000000, 0.00000000),
	Vector2(0.19322716, 0.36508368),
	Vector2(0.19772081, 0.37167025),
	Vector2(0.20221447, 0.37659925),
	Vector2(0.21159838, 0.38195481),
	Vector2(0.22775658, 0.38636157),
	Vector2(0.24646514, 0.39223725),
	Vector2(0.28291559, 0.39533492),
	Vector2(0.32411656, 0.39631509),
	Vector2(0.35012422, 0.39778534),
	Vector2(0.37359045, 0.40260311),
	Vector2(0.37866475, 0.40405353),
	Vector2(0.39300695, 0.40933505),
	Vector2(0.40203527, 0.41475737),
	Vector2(0.40654704, 0.41959706),
	Vector2(0.41627705, 0.43368949),
	Vector2(0.43401110, 0.45482812),
	Vector2(0.44361483, 0.46514052),
	Vector2(0.44916815, 0.46908682),
	Vector2(0.45577768, 0.47201306),
	Vector2(0.46979279, 0.47393070),
	Vector2(0.48195391, 0.47654165),
	Vector2(0.49094122, 0.47955410),
	Vector2(0.49992853, 0.48375815),
	Vector2(0.51899197, 0.48737150),
	Vector2(0.52585080, 0.48825853),
	Vector2(0.54014383, 0.48914556),
	Vector2(0.54737773, 0.49165311),
	Vector2(0.55333528, 0.49437062),
	Vector2(0.55801647, 0.49819155),
	Vector2(0.56251012, 0.50298723),
	Vector2(0.56700378, 0.51019766),
	Vector2(0.63440860, 0.63755248),
	Vector2(0.70204534, 0.77339761),
	Vector2(0.70627264, 0.78146230),
	Vector2(0.71049993, 0.78839365),
	Vector2(0.71489580, 0.79398188),
	Vector2(0.71962838, 0.79778686),
	Vector2(0.74259337, 0.81041522),
	Vector2(0.76017501, 0.82295567),
	Vector2(0.76862960, 0.82805098),
	Vector2(0.77722728, 0.83227159),
	Vector2(0.78174075, 0.83362932),
	Vector2(0.80244774, 0.83601229),
	Vector2(0.81291734, 0.83660803),
	Vector2(0.87369042, 0.83839526),
	Vector2(0.88239717, 0.83979916),
	Vector2(0.89983040, 0.84902816),
	Vector2(0.90872223, 0.85641302),
	Vector2(0.91921306, 0.86727195),
	Vector2(0.93595118, 0.88356034),
	Vector2(0.94065496, 0.88950407),
	Vector2(0.94504515, 0.89724571),
	Vector2(0.97886352, 0.96408280),
	Vector2(0.98309082, 0.97178806),
	Vector2(0.99154541, 0.98422445),
	Vector2(1.00000000, 1.00000000),
]

static func _axe_phase(progress: float) -> float:
	var index := 0
	while index + 2 < AXE_TIMING.size() and progress > AXE_TIMING[index + 1].x:
		index += 1
	var start: Vector2 = AXE_TIMING[index]
	var finish: Vector2 = AXE_TIMING[index + 1]
	return lerpf(start.y, finish.y, inverse_lerp(start.x, finish.x, progress))

# Swing key table. Each key is [hand midpoint in actor metres, tool shaft, blade
# direction]; the guard keys reuse the staged pose so the equip hand-off is exact.
# Key times follow _swing_clock(): guard, gather, apex, downswing, contact,
# rebound, relax, guard. The contact key is retargeted onto the measured surface.
const AXE_GUARD_HAND := Vector3(.018690, 1.088097, .527206)
const AXE_GUARD_QUAT := Quaternion(0.559488, 0.784847, -0.201213, 0.174646)
const PICK_GUARD_HAND := Vector3(.021050, 1.064823, .526177)
const PICK_GUARD_QUAT := Quaternion(0.618397, 0.785398, 0.010774, 0.024862)
const AXE_SWING := [
	[Vector3(.0187, 1.0881, .5272), Vector3.ZERO, Vector3.ZERO],
	[Vector3(-.16, 1.40, .14), Vector3(.10, .90, -.40), Vector3(.40, -.10, .90)],
	[Vector3(-.36, 1.70, -.12), Vector3(-.22, .62, -.74), Vector3(.45, .15, .88)],
	[Vector3(-.20, 1.40, .36), Vector3(.30, .88, .10), Vector3(.40, -.40, .82)],
	[Vector3(-.0125, 1.1695, .7727), Vector3(.80, .55, .05), Vector3(.35, -.25, .90)],
	[Vector3(.02, 1.12, .73), Vector3(.84, .50, .00), Vector3(.30, -.35, .88)],
	[Vector3(.03, 1.08, .62), Vector3(.94, .32, -.11), Vector3(.34, -.87, .37)],
	[Vector3(.0187, 1.0881, .5272), Vector3.ZERO, Vector3.ZERO],
]
const PICK_SWING := [
	[Vector3(.0211, 1.0648, .5262), Vector3.ZERO, Vector3.ZERO],
	[Vector3(-.02, 1.62, .02), Vector3(.95, -.03, .20), Vector3(-.05, .80, -.60)],
	[Vector3(-.03, 1.95, -.11), Vector3(.90, -.03, .43), Vector3(-.07, .72, -.69)],
	[Vector3(-.02, 1.66, .20), Vector3(.90, .10, .30), Vector3(.10, .70, -.60)],
	[Vector3(.0962, 1.4194, .7955), Vector3(.55, .60, .58), Vector3(.40, -.68, .62)],
	[Vector3(.10, 1.38, .76), Vector3(.60, .55, .55), Vector3(.40, -.70, .60)],
	[Vector3(.05, 1.18, .62), Vector3(.96, .25, .10), Vector3(.30, -.95, .10)],
	[Vector3(.0211, 1.0648, .5262), Vector3.ZERO, Vector3.ZERO],
]
const RELEASE_HIT_STOP := .025

# Swing clock in key space (0..7). A slow gathered wind-up settles at the apex,
# the strike accelerates into contact, holds a few frames on the target, bounces
# back and relaxes into the guard.
static func _swing_clock(e: float) -> float:
	if e < .36: return 2. * smoothstep(0., 1., e / .36)
	if e < .44: return 2. + .06 * (e - .36) / .08
	if e < .615:
		var s := (e - .44) / .175
		return 2.06 + 1.94 * s * s
	if e < .615 + RELEASE_HIT_STOP: return 4.
	if e < .72:
		var s := (e - .64) / .08
		return 4. + (1. - (1. - s) * (1. - s))
	return 5. + 2. * smoothstep(0., 1., (e - .72) / .28)

static func _blade_basis(shaft: Vector3, direction: Vector3) -> Basis:
	var y := shaft.normalized()
	var x := -direction.slide(y).normalized()
	return Basis(x, y, x.cross(y))

static func _swing_quats(mining: bool) -> Array[Quaternion]:
	var keys: Array = PICK_SWING if mining else AXE_SWING
	var result: Array[Quaternion] = []
	for i in keys.size():
		var q := Quaternion(_blade_basis(keys[i][1], keys[i][2]).orthonormalized()) if i > 0 and i < keys.size() - 1 else (PICK_GUARD_QUAT if mining else AXE_GUARD_QUAT).normalized()
		if not result.is_empty() and q.dot(result.back()) < 0.: q = -q
		result.append(q)
	return result

static func drive(actor: Node3D, tool: Node3D, phase: float, mining: bool) -> void:
	var elapsed := clampf(phase, 0., 1.)
	var p := elapsed if mining else _axe_phase(elapsed)
	# Body drivers on the swing clock: gather (coil back and load the rear leg),
	# strike (hips and shoulders unwind, crunch forward, weight drops over the
	# front foot) and the rebound that follows the contact beat.
	var gather := smoothstep(.0, .36, elapsed) * (1. - smoothstep(.42, .60, elapsed))
	var strike := smoothstep(.42, .615, elapsed) * (1. - smoothstep(.66, .90, elapsed))
	var crunch := strike * (1. - .35 * smoothstep(.64, .72, elapsed))
	var rig: Skeleton3D = actor.skeleton
	var pelvis: int = actor.bones.Pelvis
	var drop := .03 + .028 * gather + .055 * crunch
	var shift := -.060 * gather + .075 * crunch
	rig.set_bone_pose_position(pelvis, rig.get_bone_rest(pelvis).origin + Vector3(0., -drop, shift))
	actor._bend("Pelvis", .03 + .10 * crunch - .03 * gather, -.20 * gather + .10 * strike, .02 * gather - .02 * strike)
	actor._bend("Chest", .04 - (.10 if mining else .07) * gather + (.30 if mining else .22) * crunch, -.40 * gather + .20 * strike, -.09 * gather + .07 * strike)
	actor._bend("Head", .06 - .05 * gather - .10 * crunch, .30 * gather - .18 * strike)
	actor._keep_chest_above_hips()
	actor.forester_gait.update(phase, false, 1.8, 1., 1.)
	var grips := PICK_GRIPS if mining else AXE_GRIPS
	var gloves := PICK_GLOVES if mining else AXE_GLOVES
	var grip_mid: Vector3 = (grips[0] + grips[1]) * .5
	var size := .50 if mining else .45
	var keys: Array = PICK_SWING if mining else AXE_SWING
	var quats := _swing_quats(mining)
	var u := _swing_clock(elapsed)
	var i := clampi(int(floorf(u)), 0, keys.size() - 2)
	var t := u - float(i)
	var left: int = maxi(i - 1, 0)
	var right: int = mini(i + 2, keys.size() - 1)
	var middle: Vector3 = keys[i][0].cubic_interpolate(keys[i + 1][0], keys[left][0], keys[right][0], t)
	var spin := Basis(quats[i].spherical_cubic_interpolate(quats[i + 1], quats[left], quats[right], t))
	var tool_basis := spin.scaled(Vector3.ONE * size)
	var rig_scale: float = actor.rig_length_scale()
	# The raised hands may travel behind the shoulder plane while the arc passes overhead.
	var overhead := smoothstep(.08, .30, elapsed) * (1. - smoothstep(.44, .56, elapsed))
	# Keep both hands within bone reach by moving the whole held tool, so one
	# glove cannot silently slip away from the shaft when the other is extended.
	for _correction in 4:
		for side_index in 2:
			var side := "L" if side_index == 0 else "R"
			var wrist: Vector3 = middle+tool_basis*(grips[side_index]-grip_mid)
			var shoulder: Vector3 = actor.rig_point_to_actor(rig.get_bone_global_pose(actor.bones["UpperArm."+side]).origin)
			var separation := wrist - shoulder
			var side_clearance := Vector2(separation.x,separation.y).length()
			var front_limit := lerpf(.13,-.23,smoothstep(.045,.21,side_clearance)) - .30 * overhead
			var front_offset := maxf(0.,front_limit-separation.z)
			middle.z+=front_offset
			separation.z+=front_offset
			var upper_length := rig.get_bone_rest(actor.bones["Forearm." + side]).origin.length()
			var lower_length := rig.get_bone_rest(actor.bones["Palm." + side]).origin.length()
			var maximum := (upper_length + lower_length) * rig_scale - .018
			middle -= separation - separation.limit_length(maximum)
	# Retarget the contact beat; the approach and recovery retain their authored arc.
	if actor.work_strike_point.is_finite():
		var tip := preload("res://forester_work_swing.gd").PICK_TIP if mining else preload("res://forester_work_swing.gd").AXE_EDGE
		var target: Vector3 = actor.to_local(actor.work_strike_point)
		# Finish just beyond the measured surface so a discrete sweep crosses it.
		target += Vector3(target.x, 0.0, target.z).normalized() * (.015 if mining else .025)
		var weight := smoothstep(.44, .615, elapsed) * (1. - smoothstep(.615 + RELEASE_HIT_STOP, .84, elapsed))
		if not mining and weight > 0.0:
			# Aim the blade by turning the haft around the held midpoint.
			# This preserves arm reach when the measured bark lies ahead of
			# the original side-on swing.
			var edge_offset := tool_basis * (tip - grip_mid)
			var aim := Quaternion(edge_offset.normalized(), middle.direction_to(target))
			spin = Basis(Quaternion.IDENTITY.slerp(aim, weight)) * spin
			tool_basis = spin.scaled(Vector3.ONE * size)
		var contact := target - tool_basis * (tip - grip_mid)
		middle = middle.lerp(contact,weight)
	tool.transform = Transform3D(tool_basis, middle - tool_basis * grip_mid)
	var arm_times := PICK_HAND_TIMES if mining else AXE_HAND_TIMES
	var arm_keys := PICK_HANDS if mining else AXE_HANDS
	var arm_index := 0
	while arm_index + 2 < arm_times.size() and p > arm_times[arm_index + 1]:
		arm_index += 1
	var arm_progress := inverse_lerp(arm_times[arm_index], arm_times[arm_index + 1], p)
	var arms: Vector4 = arm_keys[arm_index].lerp(arm_keys[arm_index + 1], arm_progress)
	var wrists: Array[Vector3] = []
	var glove_poses: Array[Basis] = []
	var swivels := PackedFloat32Array()
	for side_index in 2:
		var side := "L" if side_index == 0 else "R"
		var side_sign := 1.0 if side_index == 0 else -1.0
		var glove := Basis(-side_sign * spin.y, side_sign * spin.z, -spin.x)
		var anchor: Vector3 = gloves[side_index]
		var grip: Vector3 = grips[side_index]
		var rotation := Vector2(arms[side_index * 2], arms[side_index * 2 + 1])
		if side_index == 1:
			var rear := _rear_grasp(p, mining)
			anchor = rear[0]
			var joint: Vector3 = rear[1]
			rotation = Vector2(joint.x, joint.y)
			grip.y += joint.z
		glove *= Basis(Vector3.RIGHT, rotation.y)
		var wrist: Vector3 = actor.actor_point_to_rig(tool.transform * grip) - glove * anchor
		wrists.append(wrist)
		glove_poses.append(glove)
		swivels.append(rotation.x)
	var adjustment := Vector3.ZERO
	if not mining and actor.work_strike_point.is_finite():
		# The retargeted shaft and both glove offsets must fit at the same time.
		# Rebase the whole tool instead of stretching either arm off the haft.
		var shoulders: Array[Vector3] = []
		var reaches := PackedFloat32Array()
		for side in ["L", "R"]:
			shoulders.append(rig.get_bone_global_pose(actor.bones["UpperArm." + side]).origin)
			var upper := rig.get_bone_rest(actor.bones["Forearm." + side]).origin.length()
			var lower := rig.get_bone_rest(actor.bones["Palm." + side]).origin.length()
			reaches.append(upper + lower - .0015)
		for _correction in 4:
			for hand_index in 2:
				var reach := wrists[hand_index] + adjustment - shoulders[hand_index]
				adjustment += reach.limit_length(reaches[hand_index]) - reach
		var body_adjustment: Vector3 = actor.rig_point_to_actor(adjustment) - actor.rig_point_to_actor(Vector3.ZERO)
		tool.position += body_adjustment
	for hand_index in 2:
		_fit_arm(actor, "L" if hand_index == 0 else "R", wrists[hand_index] + adjustment,
			glove_poses[hand_index], swivels[hand_index])

static func _fit_arm(actor: Node3D, side: String, palm: Vector3, hand_basis: Basis, swivel: float) -> void:
	var rig: Skeleton3D = actor.skeleton
	var arm: int = actor.bones["UpperArm."+side]
	var forearm: int = actor.bones["Forearm."+side]
	var hand: int = actor.bones["Palm."+side]
	var shoulder := rig.get_bone_global_pose(arm).origin
	var upper := rig.get_bone_rest(forearm).origin
	var lower := rig.get_bone_rest(hand).origin
	var reach := palm-shoulder
	var distance := clampf(reach.length(),.03,upper.length()+lower.length()-.001)
	var axis := reach.normalized()
	# A8: past full reach the palm must stop on the arm's reach sphere instead
	# of stretching the forearm to a haft grip it cannot touch.
	palm = shoulder+axis*distance
	var along := (upper.length_squared()-lower.length_squared()+distance*distance)/(2.0*distance)
	var sign_ := 1.0 if side=="L" else -1.0
	var pole := Vector3(.94 * sign_, -.57, .20).slide(axis).normalized().rotated(axis, swivel)
	var elbow := shoulder+axis*along+pole*sqrt(maxf(0.0,upper.length_squared()-along*along))
	var plane := axis.cross(pole).normalized()*sign_
	var arm_basis := _frame((elbow-shoulder).normalized(),plane)*_frame(upper.normalized(),Vector3.FORWARD).transposed()
	var fore_basis := _frame((palm-elbow).normalized(),plane)*_frame(lower.normalized(),Vector3.FORWARD).transposed()
	rig.set_bone_global_pose(arm,Transform3D(arm_basis,shoulder))
	rig.set_bone_global_pose(forearm,Transform3D(fore_basis,elbow))
	rig.set_bone_global_pose(hand,Transform3D(hand_basis,palm))

static func _frame(axis: Vector3, hint: Vector3) -> Basis:
	var across := hint.slide(axis).normalized()
	return Basis(across,axis,across.cross(axis))
