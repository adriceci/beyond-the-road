extends TestCase
## Orden y estados de los encargos.


func test_one_at_a_time_and_in_order() -> void:
	var book: ContractBook = _create(3)
	var first: ContractDefinition = book.contracts[0]
	var second: ContractDefinition = book.contracts[1]
	check(book.get_open() == first and book.get_state(second) == ContractBook.State.LOCKED, "empieza el primero")
	check(not book.accept(second) and book.collect() == -1 and not book.abandon(), "nada fuera de turno")
	check(book.accept(first) and not book.accept(first), "se acepta una vez")
	check(book.get_open() == null, "con uno en curso no hay otro")
	check(book.abandon() and book.get_open() == first, "al abandonarlo vuelve a estar disponible")
	check(book.accept(first) and book.collect() == 100 and book.collect() == -1, "se cobra una vez")
	check(book.money == 100, "el dinero se guarda")
	check(book.get_state(first) == ContractBook.State.DONE and not book.accept(first), "no se repite")
	check(book.get_open() == second, "sigue el segundo")


func test_repeatable_contract_waits_for_the_rest() -> void:
	var book: ContractBook = _create(2)
	book.contracts[0].repeatable = true
	book.accept(book.contracts[0])
	book.collect()
	check(book.get_state(book.contracts[0]) == ContractBook.State.DONE, "antes hay que hacer el resto")
	book.accept(book.contracts[1])
	book.collect()
	for i: int in 3:
		check(book.get_open() == book.contracts[0] and book.accept(book.contracts[0]), "se repite")
		book.collect()
	check(book.money == 500, "cada vez se cobra")


## D-07: se cobra la parte exacta, y entregar por partes no da ni más ni menos.
func test_d07_partial_payment() -> void:
	var book: ContractBook = _create(1)
	var contract: ContractDefinition = book.contracts[0]
	contract.reward = 450
	contract.required_kg = 500.0
	book.accept(contract)
	check(book.collect() == -1, "sin entregar nada no se cobra")
	check(not book.deliver(501.0) and not book.deliver(0.0), "ni de más ni nada")
	check(book.deliver(200.0) and book.get_payment() == 180 and book.get_payment(300.0) == 450, "proporcional")
	check(not book.abandon(), "con algo entregado no se abandona")
	check_near(book.get_missing(), 300.0, 1e-9, "falta")
	check(book.collect() == 180 and book.money == 180, "se cobra la parte")
	contract.repeatable = true
	book.accept(contract)
	check(book.delivered_kg == 0.0, "la siguiente empieza de cero")
	for i: int in 3:
		check(book.deliver(minf(500.0 / 3.0, book.get_missing())), "por tercios")
	check(book.get_missing() == 0.0 and book.collect() == 450, "tres tercios son el total")


func test_state_survives_and_bad_states_are_rejected() -> void:
	var book: ContractBook = _create(3)
	book.accept(book.contracts[0])
	book.collect()
	book.accept(book.contracts[1])
	var state: Dictionary = book.to_dictionary()
	var other: ContractBook = _create(3)
	check(other.is_valid(state), "válido")
	other.restore(state)
	check(other.active == other.contracts[1] and other.to_dictionary() == state, "igual")
	for bad: Variant in [null, {}, _change(state, "done", 3), _change(state, "active", "otro"),
			_change(state, "money", -1), _change(state, "delivered_kg", NAN), _change(state, "delivered_kg", 1.0)]:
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
