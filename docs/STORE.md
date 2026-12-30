# What apps keep: predicates, SwiftData, Core Data

One engine (`store*.blood`) holds the data of SwiftData and of Core Data. The two frameworks are
thin layers in front of it that speak Apple's words. Predicates and sort descriptors work on the
engine's values where they are; the app's objects are only made for what was found.

```
predicates*.blood          Predicate, Expression, PredicateExpressions
swift_orders*.blood        SortDescriptor, KeyPathComparator, SortComparator and the comparators
fnd_predicate*.blood       NSPredicate, NSExpression, and both in keyed archives
swiftdata*.blood           @Model, ModelContainer, ModelContext, Schema, @Query, @ModelActor, history
coredata*.blood            models (.momd or made in code), stacks, contexts, objects, fetching, sections,
                           migration, persistent history, @FetchRequest
store*.blood               the engine
```

Neither framework costs anything in an app that does not link it: their parts are kits that wake
when the loader meets a name of theirs (`loader.add_ours`).

## The engine

- A **kind** (`store.blood`) is what Apple calls an entity: columns with a sort, a default, a place in
  the block, relationships with their inverse and delete rule. `swiftdata.kinds` makes one from a
  class's `schemaMetadata`, `coredata.model` from an `NSEntityDescription`.
- A **block** is the values of one thing, laid out by its kind. SwiftData's blocks hold Swift values as
  they are, Core Data's hold objects.
- An **id** says kind, row and store. It is a number until somebody asks for a `PersistentIdentifier`
  or an `NSManagedObjectID`.
- **Tables** (`store.tables`) are the rows of a store in memory, in the order they were first saved. All
  containers of an app that name the same file share one store.
- A **context** (`store.context`) has a *record* for each thing the app holds. The first change to a
  record copies its block, so other contexts and the store see nothing until `save`.
- `store.links` keeps both sides of relationships in step and carries out delete rules;
  `store.rules` checks counts, missing values and uniqueness (SwiftData replaces the older row, Core
  Data reports a conflict or follows the merge policy); `store.search` finds rows with predicates and
  sort descriptors; `store.undo` takes changes back; `store.history` remembers who changed what.

Everything is in the app's memory, files too (`fnd_files.blood`), so a forked copy goes on with its own
data and shares the pages it does not change.

### The file

`store_file.blood` describes it: a journal of entries, each with its length and a check. A save adds one
entry, so it costs what has changed. A file that ends in the middle of an entry is as if that save had
not happened. Kinds and columns are found by name, or by the name they had before, which is all a
lightweight migration is. When most of a file is about rows that have changed since, it is written
anew. `store_file_tests.blood` cuts a file at every byte.

It is not SQLite's format: an app that brings a store made elsewhere gets error 259 when it opens it.

## Predicates

`#Predicate` expands to calls that nest structs of `PredicateExpressions`; `predicates.names.NODES` lists
them all, one row each: their operands, what they give, and the names of their functions, which
`own_name` builds the way the compiler mangles them. `predicates.evaluate` walks such a tree over
values in memory. To add a node, add a row and an arm in `predicates.value`, in `predicates.show`
(how it prints) and in `predicates.objects` (as an `NSPredicate`).

For SwiftData the variable of a predicate is a row, not an object: a key path that leads to a stored
property reads the block (`store.search`), any other asks the app's getter for a real model.

## SwiftData

A property of a `@Model` class calls `getValue(forKey:)` and `setValue(forKey:to:)` with its key path;
`swiftdata.blood` finds the column by the key path's address and reads or writes the block.
Observation is the app's own `ObservationRegistrar`, which the macro calls.

`@Query` (`swiftdata_views.blood`) keeps a *link* to the context. When anything in the context changes, or
it saves, every view that reads its query runs again once, as on a phone; the store is only asked again
where the answer may be another. A context that saves by itself does so a while after a change, and
when the app leaves the screen.

Functions are rows in `swiftdata.names` (`MODEL_TABLE`, `CONTEXT_TABLE`, `SCHEMA_TABLE`), done in
`swiftdata.calls`. Properties that are only a field are rows of `PROPERTIES`.

## Core Data

Classes that are little more than properties are lines in `coredata.model.CLASSES` and its like
(`kits.objects`), methods are rows of `coredata.names.TABLE`, done in `coredata.calls`. When a context
first uses a model, `coredata.model` freezes it, makes the kinds and gives the classes of entities
an accessor for every `@NSManaged` property and every `addXObject:` method they declare.

`coredata.contexts` collects what has changed and tells it at the end of the run loop's turn: first
controllers of fetched results, then observers, then `@FetchRequest`s. `coredata.stack` opens stores and
answers with Apple's errors and metadata; `coredata.migration` runs stages. A compiled model is a keyed
archive; `coredata_archive.blood` lists the keys.

`NSPersistentCloudKitContainer` is an `NSPersistentContainer`: nothing leaves the phone.

## Trying it

```sh
sh fixtures/swift/check.sh StoTrips StoBooks StoCoreD   # tests called Sto... are about this
python3 fixtures/swift/leaks.py StoTrips                # what is never freed
```

In a test with [`nav`](NAVIGATION_DSL.md), `nav.relaunch()` ends the app and starts it anew with the files,
defaults and keychain it left; `nav.leave()` and `nav.return_app()` take it to the home screen and back:

```
nav.tap(nav.button("Add"))?
nav.relaunch()?
nav.expect(nav.text("one"))?
```

`nav.relaunch_with(["-SEED", "keep"])` does it with other launch arguments, for an app whose tests have it fill
its store at launch.

## What is not there

- Custom `DataStore`s of SwiftData; its `Schema` made from classes only, not from the app's own entities.
- `NSMigrationManager`, `NSEntityMigrationPolicy` and mapping models. Stages and lightweight migration
  do what most apps have them for; an app with a `.cdm` for which nothing can be inferred gets an error.
- `NSIncrementalStore`s and `NSAtomicStore`s of the app's own.
- Predicates of SwiftData that Apple's SQL cannot express fail there and work here.
- Sync with iCloud, and Spotlight's index of Core Data.
