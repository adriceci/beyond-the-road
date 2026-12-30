extends TestCase
## Orden y estados de los encargos.


func test_one_at_a_time_and_in_order() -> void:
	var book: ContractBook = _create(3)
	var first: ContractDefinition = book.contracts[0]
	var second: ContractDefinition = book.contracts[1]
	check(book.get_open() == first and book.get_state(second) == ContractBook.State.LOCKED, "empieza el primero")
	check(not book.accept(second) and not book.complete() and not book.abandon(), "nada fuera de turno")
	check(book.accept(first) and not book.accept(first), "se acepta una vez")
	check(book.get_open() == null, "con uno en curso no hay otro")
	check(book.abandon() and book.get_open() == first, "al abandonarlo vuelve a estar disponible")
	check(book.accept(first) and book.complete() and not book.complete(), "se cumple una vez")
	check(book.get_state(first) == ContractBook.State.DONE and not book.accept(first), "no se repite")
	check(book.get_open() == second, "sigue el segundo")


func test_unavailable_contract_is_never_offered() -> void:
	var book: ContractBook = _create(1)
	book.contracts[0].available = false
	check(book.get_open() == null and not book.accept(book.contracts[0]), "cerrado")


func test_state_survives_and_bad_states_are_rejected() -> void:
	var book: ContractBook = _create(3)
	book.accept(book.contracts[0])
	book.complete()
	book.accept(book.contracts[1])
	var state: Dictionary = book.to_dictionary()
	var other: ContractBook = _create(3)
	check(other.is_valid(state), "válido")
	other.restore(state)
	check(other.active == other.contracts[1] and other.to_dictionary() == state, "igual")
	for bad: Variant in [null, {}, {"active": "", "done": 3}, {"active": "otro", "done": PackedStringArray()}]:
		check(not book.is_valid(bad), "no válido: %s" % bad)


func _create(count: int) -> ContractBook:
	var book := ContractBook.new()
	for i: int in count:
		var contract := ContractDefinition.new()
		contract.contract_id = "c%d" % i
		book.contracts.append(contract)
	return book
