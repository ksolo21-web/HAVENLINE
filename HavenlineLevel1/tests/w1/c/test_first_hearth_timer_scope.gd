extends SceneTree
## Offline Lane C proof. Trusted inputs and job state are entirely synthetic;
## does not implement billing, grants, authoritative time, or any RPC.
const Wallet = preload("res://w1/store/wallet_fixture.gd")
const Kind = Wallet.TimerKind

class Rehearsal:
 var wallets := {}
 var jobs := {}
 var receipts := {}
 var progression := {"level": 5, "build_receipts": 0, "outputs": 0}
 func key(account: String, timer: String) -> String:
  return JSON.stringify([account, timer])
 func snapshot() -> Dictionary:
  var balances := {}
  for account in wallets:
   balances[account] = wallets[account].snapshot()
  return {"wallets": balances, "jobs": jobs.duplicate(true), "receipts": receipts.duplicate(true), "progression": progression.duplicate(true)}
 func skip(scope: Dictionary, order: Dictionary) -> Dictionary:
  var account: String = str(scope.get("account", ""))
  if scope.get("verified", false) != true or not wallets.has(account):
   return {}
  var request: String = str(order.get("request", ""))
  if request.is_empty() or order.get("timer","").is_empty():
   return {}
  var receipt_key := key(account, request)
  if receipts.has(receipt_key):
   var prior: Dictionary = receipts[receipt_key]
   return prior.result.duplicate(true) if prior.order == order else {}
  var timer_key := key(account, order.timer)
  var row: Dictionary = jobs.get(timer_key, {})
  if row.is_empty() or row.revision != order.revision or not row.started or not row.funded:
   return {}
  var left: int = wallets[account].skip_timer(true, timer_key, row.kind, row.remaining, true, 0, row.free_finish)
  if left < 0: return {}
  row.remaining = left
  row.revision += 1
  var answer := {"timer": order.timer, "revision": row.revision, "remaining": left}
  receipts[receipt_key] = {"order": order.duplicate(true), "result": answer.duplicate(true)}
  return answer

var checks := 0
var failures := 0
func check(test: bool, label: String) -> void:
 checks += 1
 if not test:
  failures += 1
  printerr(label)
func req(id: String, timer: String, rev: int) -> Dictionary:
 return {"request": id, "timer": timer, "revision": rev}
func row(kind: int, remaining: int, started := true, funded := true, free_finish := false) -> Dictionary:
 return {"kind":kind,"remaining":remaining,"revision":7,"started":started,"funded":funded,"free_finish":free_finish}
func denied(model: Rehearsal, scope: Dictionary, request: Dictionary, label: String) -> void:
 var before := model.snapshot()
 check(model.skip(scope,request).is_empty() and model.snapshot() == before,label)

func _initialize() -> void:
 var m := Rehearsal.new()
 var a := {"verified":true,"account":"fixture-A"}
 var b := {"verified":true,"account":"fixture-B"}
 m.wallets[a.account] = Wallet.new()
 m.wallets[b.account] = Wallet.new()
 var initial := m.snapshot()
 check(not m.wallets[a.account].first_hearth(true,4,"early") and m.snapshot()==initial,"verified L4 not eligible")
 for context in [a,b]:
  check(m.wallets[context.account].first_hearth(true,5,"stub:"+context.account),"synthetic pack granted")
  check(m.wallets[context.account].snapshot() == [0,16,0,0,3],"mock paid class separate from earned")
 var after_pack := m.snapshot()
 check(not m.wallets[a.account].first_hearth(true,5,"stub:"+a.account) and m.snapshot()==after_pack,"duplicate pack receipt ignored")
 check(not m.wallets[a.account].first_hearth(true,6,"alternate") and m.snapshot()==after_pack,"new receipt cannot grant another pack")
 m.jobs[m.key(a.account,"build")] = row(Kind.BUILD,2820)
 m.jobs[m.key(b.account,"build")] = row(Kind.BUILD,2820)
 m.jobs[m.key(a.account,"prod")] = row(Kind.PRODUCTION,1799)
 m.jobs[m.key(a.account,"cap")] = row(Kind.BUILD,1801)
 m.jobs[m.key(a.account,"future")] = row(Kind.BUILD,1800,false)
 m.jobs[m.key(a.account,"unfunded")] = row(Kind.PRODUCTION,1800,true,false)
 m.jobs[m.key(a.account,"free")] = row(Kind.BUILD,60,true,true,true)
 m.jobs[m.key(a.account,"raid")] = row(Kind.RAID,1800)
 m.jobs[m.key(a.account,"depleted")] = row(Kind.BUILD,1800)
 var unchanged: Dictionary = m.progression.duplicate()
 denied(m,{"verified":false,"account":a.account},req("r","build",7),"unverified scope cannot consume")
 denied(m,b,req("r","prod",7),"another account cannot use this timer")
 denied(m,a,req("r","build",6),"stale revision cannot consume")
 denied(m,a,req("r","future",7),"not started cannot consume")
 denied(m,a,req("r","unfunded",7),"no normal inputs cannot consume")
 denied(m,a,req("r","free",7),"free finish first")
 denied(m,a,req("r","raid",7),"raid cannot consume")
 var order := req("r","build",7)
 # Caller hints do not substitute for the trusted mock timer row.
 order["remaining"] = 1
 order["funded"] = false
 var first := m.skip(a,order)
 check(first == {"timer":"build","revision":8,"remaining":1020},"trusted 47 minutes becomes 17 despite caller hints")
 check(m.wallets[a.account].snapshot() == [0,16,0,0,2],"exactly one token consumed")
 var after_first := m.snapshot()
 check(m.skip(a,order)==first and m.snapshot()==after_first,"same request replays exactly")
 denied(m,a,req("r","prod",7),"request ID cannot be repurposed")
 denied(m,a,req("new","build",8),"same timer cannot be skipped twice")
 var other := m.skip(b,order)
 check(other == first and m.wallets[b.account].snapshot()[4]==2 and m.wallets[a.account].snapshot()[4]==2,"same local ID is isolated per account")
 check(m.skip(a,req("prod-r","prod",7)).get("remaining",-1)==0,"1799 seconds reaches zero")
 check(m.skip(a,req("cap-r","cap",7)).get("remaining",-1)==1,"1801 seconds leaves one")
 denied(m,a,req("none","depleted",7),"fourth token cannot be used")
 check(m.progression == unchanged and m.wallets[a.account].gem_offer_count(5)==0,"timer change cannot grant a plot, level, or output")
 check(m.wallets[a.account].snapshot()==[0,16,0,0,0] and m.wallets[b.account].snapshot()==[0,16,0,0,2],"only scoped tokens change")
 print("FIRST HEARTH TIMER SCOPE %d/%d" % [checks-failures,checks])
 quit(1 if failures else 0)
