class_name FarService
## How this copy of the game reaches Firestore. The key of the project is not in the repository: it is put
## into online.json when the game is built, see docs/online.md. Without it there is no playing with others.

const PROJECT := "hakawy-el-ahawy"
const FILE := "res://online.json"

## Another server, for tests.
static var address := ""


static func is_there() -> bool:
	return not address.is_empty() or not _key().is_empty()


## A table nobody sits at yet.
static func table(kind: int) -> FarTable:
	var desk := Firestore.new("test" if address else PROJECT, _key(), address)
	desk.renewal = FarBook.ours().renewal
	desk.signed_in.connect(_remember.bind(desk))
	var made := FarTable.new(desk)
	made.kind = kind
	made.me = FarBook.ours().me
	return made


static func _remember(desk: Firestore) -> void:
	if FarBook.ours().renewal != desk.renewal:
		FarBook.ours().renewal = desk.renewal
		FarBook.ours().save()


static func _key() -> String:
	var data: Variant = PackFiles.parse(FileAccess.get_file_as_bytes(FILE)) if FileAccess.file_exists(FILE) else null
	return str(data.get("key", "")) if data is Dictionary else ""
