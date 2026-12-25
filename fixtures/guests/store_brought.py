"""Makes store_brought.app/Core.sqlite and Late.sqlite: stores as Core Data makes them on a phone, with
the tables that it has for the model in store_brought.m. Late.sqlite has its last rows in a journal
beside it, as an app has that copies its files while they are open.

    python3 -I fixtures/guests/store_brought.py fixtures/guests/store_brought.app
"""
import os, plistlib, shutil, sqlite3, sys

folder = sys.argv[1]
UID = bytes.fromhex("00112233445566778899aabbccddeeff")


def archived(texts):
    objects = ["$null", {"$class": plistlib.UID(2 + len(texts)), "NS.objects": [plistlib.UID(2 + i) for i in range(len(texts))]}]
    objects += texts + [{"$classname": "NSArray", "$classes": ["NSArray", "NSObject"]}]
    return plistlib.dumps({"$version": 100000, "$archiver": "NSKeyedArchiver", "$top": {"root": plistlib.UID(1)}, "$objects": objects}, fmt=plistlib.FMT_BINARY)


def make(name, late):
    path = os.path.join(folder, name)
    for end in ("", "-wal", "-shm"):
        if os.path.exists(path + end):
            os.remove(path + end)
    db = sqlite3.connect(path + ".making")
    db.execute("pragma page_size=4096")
    if late:
        db.execute("pragma journal_mode=wal")
    db.executescript("""
CREATE TABLE ZANIMAL ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZLEGS INTEGER, ZWILD INTEGER, ZLARGE INTEGER, ZOWNER INTEGER, ZWAITS INTEGER, Z_FOK_WAITS INTEGER, ZBESTOF INTEGER, ZBORN TIMESTAMP, ZSIZE FLOAT, ZWEIGHT FLOAT, ZPRICE DECIMAL, ZNAME VARCHAR, ZTRICK VARCHAR, ZPAGE VARCHAR, ZUID BLOB, ZPHOTO BLOB, ZWORDS BLOB );
CREATE INDEX ZANIMAL_ZOWNER_INDEX ON ZANIMAL (ZOWNER);
CREATE TABLE ZOWNER ( Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZBEST INTEGER, ZNAME VARCHAR );
CREATE TABLE Z_1FANS ( Z_1LIKES INTEGER, Z_3FANS INTEGER, PRIMARY KEY (Z_1LIKES, Z_3FANS) );
CREATE TABLE Z_1RANKED ( Z_1RANKS INTEGER, Z_3RANKED INTEGER, Z_FOK_1RANKS INTEGER, PRIMARY KEY (Z_1RANKS, Z_3RANKED) );
CREATE TABLE Z_3KNOWN ( Z_3KNOWN INTEGER, Z_3KNOWS INTEGER, PRIMARY KEY (Z_3KNOWN, Z_3KNOWS) );
CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER PRIMARY KEY, Z_NAME VARCHAR, Z_SUPER INTEGER, Z_MAX INTEGER);
CREATE TABLE Z_METADATA (Z_VERSION INTEGER PRIMARY KEY, Z_UUID VARCHAR(255), Z_PLIST BLOB);
CREATE TABLE Z_MODELCACHE (Z_CONTENT BLOB);
""")
    db.executemany("insert into Z_PRIMARYKEY values (?,?,?,?)", [(1, "Animal", 0, 7), (2, "Dog", 1, 0), (3, "Owner", 0, 2)])
    facts = {"NSStoreType": "SQLite", "NSStoreModelVersionIdentifiers": [""], "NSPersistenceFrameworkVersion": 1414, "NSStoreModelVersionHashesVersion": 3, "_NSAutoVacuumLevel": "2", "made by": "hand"}
    db.execute("insert into Z_METADATA values (1, 'A5B1D8F2-3C44-4E5F-8A6B-0123456789AB', ?)", (plistlib.dumps(facts, fmt=plistlib.FMT_BINARY),))
    db.execute("insert into ZANIMAL (Z_PK,Z_ENT,Z_OPT,ZLEGS,ZWILD,ZLARGE,ZOWNER,ZWAITS,Z_FOK_WAITS,ZBORN,ZSIZE,ZWEIGHT,ZPRICE,ZNAME,ZPAGE,ZUID,ZPHOTO,ZWORDS) values (1,1,2,4,1,?,1,1,2048,100.25,0.5,4.5,9.99,'Cat','https://example.com/cat',?,?,?)",
               (1 << 40, UID, b"\x01small", archived(["p", "q"])))
    db.commit()
    copies = [""]
    if late:
        db.execute("pragma wal_checkpoint(truncate)")
        copies.append("-wal")
    db.execute("insert into ZANIMAL (Z_PK,Z_ENT,Z_OPT,ZOWNER,ZWAITS,Z_FOK_WAITS,ZBESTOF,ZNAME,ZTRICK,ZPHOTO) values (7,2,2,1,1,1024,1,'Rex','sit',?)", (b"\x025D2B7C1E-0F4A-4B7C-9D3E-6A1B2C3D4E5F\x00",))
    db.executemany("insert into ZOWNER values (?,3,1,?,?)", [(1, 7, "Ada"), (2, None, "Bob")])
    db.executemany("insert into Z_1FANS values (?,?)", [(1, 1), (1, 2), (7, 2)])
    db.executemany("insert into Z_1RANKED values (?,?,?)", [(1, 2, 2048), (7, 2, 1024)])
    db.execute("insert into Z_3KNOWN values (1, 2)")
    db.commit()
    for end in copies:
        shutil.copyfile(path + ".making" + end, path + end)
    db.close()
    for end in ("", "-wal", "-shm"):
        if os.path.exists(path + ".making" + end):
            os.remove(path + ".making" + end)
    beside = os.path.join(folder, "." + name.split(".")[0] + "_SUPPORT", "_EXTERNAL_DATA")
    os.makedirs(beside, exist_ok=True)
    with open(os.path.join(beside, "5D2B7C1E-0F4A-4B7C-9D3E-6A1B2C3D4E5F"), "wb") as f:
        f.write(b"B" * 5000)


make("Core.sqlite", False)
make("Late.sqlite", True)
