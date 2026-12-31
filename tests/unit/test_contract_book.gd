extends TestCase
## Estados de los encargos, varios a la vez, y su pago.


func test_several_at_the_same_time() -> void:
	var book: ContractBook = _create(3)
	var a: ContractDefinition = book.contracts[0]
	var b: ContractDefinition = book.contracts[1]
	var c: ContractDefinition = book.contracts[2]
	check(book.get_state(c) == ContractBook.State.OPEN, "todos disponibles desde el principio")
	check(book.collect(a) == -1 and not book.abandon(a), "sin aceptar no se puede nada")
	check(book.accept(c) and book.accept(a) and book.accept(b) and book.active.size() == 3, "tres en curso")
	check(not book.accept(a), "el mismo no se acepta dos veces")
	check(book.collect(a) == 100 and book.collect(a) == -1 and book.money == 100, "se cobra una vez")
	check(book.active == ([c, b] as Array[ContractDefinition]), "los demás siguen")
	check(book.abandon(b) and book.get_state(b) == ContractBook.State.OPEN, "abandonar uno no toca al otro")
	check(book.collect(c) == 100 and book.money == 200, "en cualquier orden")
	check(book.get_state(a) == ContractBook.State.DONE and not book.accept(a), "lo hecho no se repite")
	check(book.has_new("cabin") and book.accept(b) and not book.has_new("cabin"), "solo queda el abandonado")


func test_repeatable_contract() -> void:
	var book: ContractBook = _create(1)
	var contract: ContractDefinition = book.contracts[0]
	contract.repeatable = true
	for i: int in 3:
		check(book.accept(contract) and book.collect(contract) == 100, "se repite")
	check(book.money == 300 and not book.has_new("cabin"), "cada vez se cobra, pero ya no es nuevo")


## D-07: se cobra la parte exacta, y entregar por partes no da ni más ni menos.
func test_d07_partial_payment() -> void:
	var book: ContractBook = _create(2)
	var contract: ContractDefinition = book.contracts[0]
	var other: ContractDefinition = book.contracts[1]
	for each: ContractDefinition in book.contracts:
		each.reward = 450
		each.required_kg = 500.0
		each.repeatable = true
		book.accept(each)
	check(book.collect(contract) == -1, "sin entregar nada no se cobra")
	check(not book.deliver(contract, 501.0) and not book.deliver(contract, 0.0), "ni de más ni nada")
	check(book.deliver(contract, 200.0) and book.get_payment(contract) == 180
			and book.get_payment(contract, 300.0) == 450, "proporcional")
	check(not book.abandon(contract), "con algo entregado no se abandona")
	check_near(book.get_missing(contract), 300.0, 1e-9, "falta")
	check_near(book.get_missing(other), 500.0, 1e-9, "cada uno lleva su cuenta")
	check(book.collect(contract) == 180 and book.money == 180, "se cobra la parte")
	book.accept(contract)
	check(book.get_delivered(contract) == 0.0, "la siguiente empieza de cero")
	for i: int in 3:
		check(book.deliver(contract, minf(500.0 / 3.0, book.get_missing(contract))), "por tercios")
	check(book.get_missing(contract) == 0.0 and book.collect(contract) == 450, "tres tercios son el total")


func test_state_survives_and_bad_states_are_rejected() -> void:
	var book: ContractBook = _create(3)
	book.contracts[1].required_kg = 50.0
	for contract: ContractDefinition in book.contracts:
		book.accept(contract)
	book.collect(book.contracts[0])
	book.deliver(book.contracts[1], 20.0)
	var state: Dictionary = book.to_dictionary()
	var other: ContractBook = _create(3)
	other.contracts[1].required_kg = 50.0
	check(other.is_valid(state), "válido")
	other.restore(state)
	check(other.active.size() == 2 and other.to_dictionary() == state, "igual")
	for bad: Variant in [null, {}, _change(state, "done", 3), _change(state, "active", "c1"),
			_change(state, "active", PackedStringArray(["otro"])), _change(state, "active", PackedStringArray(["c1", "c1"])),
			_change(state, "money", -1), _change(state, "delivered", {"c1": NAN}),
			_change(state, "delivered", {"c1": 51.0}), _change(state, "delivered", {"c0": 0.0}),
			_change(state, "delivered", {3: 1.0})]:
		check(not book.is_valid(bad), "no válido: %s" % bad)


func _change(state: Dictionary, key: String, value: Variant) -> Dictionary:
	var result: Dictionary = state.duplicate()
	result[key] = value
	return result


func _create(count: int) -> ContractBook:
	var book := ContractBook.new()
	for i: int in count:
		var contract := ContractDefinition.new()
		contract.contract_id = "c%d" % i
		contract.reward = 100
		book.contracts.append(contract)
	return book
