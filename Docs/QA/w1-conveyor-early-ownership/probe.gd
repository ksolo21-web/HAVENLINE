extends "res://tests/qa_t11_basic_placement.gd"

const P=preload("res://field_progression.gd")

func writer(_profile:String)->void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var book=field.inventory
	for id:String in P.LINES:
		var dock=field.opening_hud.camp_dock
		field.actor.global_position=Vector3(1.15,0,.9)
		for i in 4:await physics_frame
		tap(dock.build.get_global_rect().get_center(),7)
		for i in 3:await physics_frame
		var choice:=Vector2.INF
		for page in 12:
			var more:=Vector2.INF
			for entry in dock.commands:
				if entry[1]==id:choice=entry[0].get_global_rect().get_center()
				elif entry[1]=="list_next":more=entry[0].get_global_rect().get_center()
			if choice.is_finite() or not more.is_finite():break
			tap(more,7)
			for i in 3:await physics_frame
			if dock.list_page==0:break
		verify(id+" appears in real Build menu while player is on L1",choice.is_finite() and book.settlement.level==1)
		if not choice.is_finite():return
		tap(choice,7)
		verify(id+" exposes a payable plot on L1",book.offer_open(id) and field.offer_floors[id].visible and not book.complete(id))
		var bill:Dictionary=book.remaining(id).duplicate()
		var expected:Dictionary={"wood":10,"stone":6} if id==P.FOOD_LINE else {"wood":16,"stone":12}
		verify(id+" uses the authored bill exactly",bill==expected)
		for kind:String in bill:supply(kind,bill[kind])
		for kind:String in bill:
			for i in int(bill[kind]): book.payment(id,kind,false)
		field._finish_purchase(id)
		field._persist_world()
		field.flush_saves()
		verify(id+" native receipt accepts the authored payment on L1",not field.persist_blocked and book.complete(id) and book.paid.get(id)==expected and book.build_order.count(id)==1 and book.settlement.level==1)
		report[id]={"actual_level":book.settlement.level,"paid":book.paid.get(id,{})}
		if not book.complete(id):return

func placement_cold(_profile:String)->void:
	var book=field.inventory
	verify("cold restart still owns both belts on Level 1",not field.persist_blocked and book.settlement.level==1 and book.complete(P.FOOD_LINE) and book.complete(P.SUPPLY_LINE))
	verify("cold restart keeps one receipt per belt and no second bill",book.build_order.count(P.FOOD_LINE)==1 and book.build_order.count(P.SUPPLY_LINE)==1 and book.remaining(P.FOOD_LINE).values().all(func(n):return n==0) and book.remaining(P.SUPPLY_LINE).values().all(func(n):return n==0))
