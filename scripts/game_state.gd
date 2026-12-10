extends RefCounted

## Plain game model: levels, lives, recovered words, kaidah questions.
## Holds no nodes and draws nothing, so the whole loop can be tested headless.

signal lives_changed(lives: int, max_lives: int)
signal words_changed(found: int, total: int)
signal word_found(entry: Dictionary, found: int, total: int)
signal kaidah_changed(correct: int, required: int)
signal question_asked(question: Dictionary, number: int)
signal answered(correct: bool, chosen: int, question: Dictionary)
signal level_started(index: int, level: Dictionary)
signal level_cleared(index: int, level: Dictionary)
signal run_lost()
signal run_won()

enum Phase { EXPLORE, QUESTION, CLEARED, LOST, WON }

const MAX_LIVES := 3
const BANK_PATH := "res://data/bank.json"

var levels: Array = []
var level_index := 0
var lives := MAX_LIVES
var score := 0
var phase := Phase.EXPLORE

var taken: Array = []          # word indices of the current level already found
var collection: Array = []     # {ar, latin, id, level} for every word recovered
var kaidah_correct := 0
var current_question: Dictionary = {}

var _queue: Array = []
var _asked := 0


func load_bank() -> bool:
	var file := FileAccess.open(BANK_PATH, FileAccess.READ)
	if file == null:
		push_error("bank not found: " + BANK_PATH)
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("levels"):
		push_error("bank is not valid JSON")
		return false
	levels = parsed["levels"]
	return levels.size() > 0


func begin() -> void:
	level_index = 0
	lives = MAX_LIVES
	score = 0
	collection.clear()
	_start_level()


func level_data() -> Dictionary:
	return levels[level_index]


func is_last_level() -> bool:
	return level_index >= levels.size() - 1


func _start_level() -> void:
	phase = Phase.EXPLORE
	taken.clear()
	kaidah_correct = 0
	current_question = {}
	var count: int = level_data()["questions"].size()
	_queue.clear()
	for i in count:
		_queue.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331 + level_index * 97
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = _queue[i]
		_queue[i] = _queue[j]
		_queue[j] = swap
	_asked = 0
	level_started.emit(level_index, level_data())
	_emit_all()


func _emit_all() -> void:
	lives_changed.emit(lives, MAX_LIVES)
	words_changed.emit(found_count(), word_total())
	kaidah_changed.emit(kaidah_correct, guardians_required())


func word_total() -> int:
	return level_data()["words"].size()


func words() -> Array:
	return level_data()["words"]


func found_count() -> int:
	return taken.size()


func found_flags() -> Array:
	var flags: Array = []
	for i in word_total():
		flags.append(taken.has(i))
	return flags


func guardians_required() -> int:
	return int(level_data().get("guardians", 3))


func take_word(index: int) -> bool:
	if phase != Phase.EXPLORE or taken.has(index):
		return false
	var entry: Dictionary = words()[index]
	taken.append(index)
	collection.append({
		"ar": entry["ar"], "latin": entry["latin"], "id": entry["id"],
		"level": level_index,
	})
	score += 10
	word_found.emit(entry, found_count(), word_total())
	words_changed.emit(found_count(), word_total())
	return true


func gate_ready() -> bool:
	return found_count() >= word_total() and kaidah_correct >= guardians_required()


func gate_missing() -> String:
	var words_left := word_total() - found_count()
	var kaidah_left := guardians_required() - kaidah_correct
	if words_left > 0 and kaidah_left > 0:
		return "%d kata lagi · %d kaidah lagi" % [words_left, kaidah_left]
	if words_left > 0:
		return "%d kata lagi tersembunyi di jalur" % words_left
	if kaidah_left > 0:
		return "%d penjaga belum ditaklukkan" % kaidah_left
	return "Gerbang terbuka"


func ask() -> Dictionary:
	if phase != Phase.EXPLORE:
		return {}
	var questions: Array = level_data()["questions"]
	if _asked >= _queue.size():
		_asked = 0
	var q: Dictionary = questions[_queue[_asked]]
	_asked += 1
	current_question = q
	phase = Phase.QUESTION
	question_asked.emit(q, _asked)
	return q


func answer(choice: int) -> bool:
	if phase != Phase.QUESTION:
		return false
	var correct_index: int = int(current_question.get("answer", 0))
	var ok := choice == correct_index
	if ok:
		kaidah_correct += 1
		score += 25 + level_index * 10
		phase = Phase.EXPLORE
	else:
		lives -= 1
		phase = Phase.EXPLORE
	answered.emit(ok, choice, current_question)
	lives_changed.emit(lives, MAX_LIVES)
	kaidah_changed.emit(kaidah_correct, guardians_required())
	current_question = {}
	if lives <= 0:
		phase = Phase.LOST
		run_lost.emit()
	return ok


func clear_gate() -> bool:
	if not gate_ready():
		return false
	phase = Phase.CLEARED
	level_cleared.emit(level_index, level_data())
	return true


func advance() -> bool:
	if phase != Phase.CLEARED:
		return false
	if is_last_level():
		phase = Phase.WON
		run_won.emit()
		return false
	level_index += 1
	score += 50
	_start_level()
	return true


func retry() -> void:
	lives = MAX_LIVES
	_start_level()
