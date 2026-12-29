# The six classes, and the replacement procedure

Read on demand from `/setlist-sdd:test-audit`. The assertion and what it reads decide the class, never the
framework or the style. Where two classes fit, the first of this order decides:
cannot fail, defect pin, mock-only, wording or internals, behaviour. Duplicate
is asked last, of a test that would otherwise be kept, and then it decides.

## 1. Behaviour

It checks what a user or a caller can see, and a plausible wrong change to the
code turns it red. Ask: which wrong change turns it red?

```python
def test_total_adds_tax():
    assert total([100], tax=0.08) == 108   # the break: the tax is ignored
```

```go
func TestParseQuoted(t *testing.T) {
	if got := Parse(`"a b"`); len(got) != 1 { // the break: a split on every space
		t.Fatalf("got %d fields", len(got))
	}
}
```

A test that expects an error is behaviour: it goes red when the check is deleted.

```python
def test_negative_quantity_is_refused():
    with pytest.raises(ValueError):   # the break: the check is taken out
        add(item, -1)
```

So is a test that enforces a rule over the source files, whose break is a file
that breaks the rule: no import across a boundary, a rollback for each migration,
one version in two manifests.

## 2. Defect pin

It protects one defect that happened, tied to it by its name, a comment or a
commit. Ask: which defect would come back unseen if it went? One whose assertion
is class 3 or 4 by its own question is still a defect pin: it is replaced, and
its replacement keeps the defect. One that reads what the code did is sound on one
input, and is kept.

```javascript
test("a row with an empty title is still exported (issue 41)", () => {
  expect(exportRows([{ title: "" }])).toHaveLength(1);
});
```

```java
@Test void negativeQuantityIsRejected_issue212() {
  assertThrows(IllegalArgumentException.class, () -> cart.add(item, -1));
}
```

## 3. Wording or internals

It pins wording, layout, a count or a private internal that is no contract. So
does a test that a source file holds some text, with no rule behind it. A
snapshot is judged by its content: a format a program reads is the contract,
incidental markup is wording. Ask: does a program, or a contract someone wrote
down, rely on this exact value? If so it is the contract (an error code a script
parses, a file format), and the test is behaviour. So is a test of text the code
computed: the text is what the function returns, or it carries a value the code
worked out, as a total on a page does.

```typescript
expect(screen.getByRole("alert").textContent)
  .toBe("Oops! Something went wrong, please try again later.");
```

```ruby
expect(File.read("lib/slug.rb")).to include("def slugify")
```

## 4. Mock-only

It reads nothing the code decided: only that a mock was called, or the answer the
mock was told to give. Ask: what does it read that the code itself decided? Where
the call to something slow, paid, remote or handed in by the caller (a callback, a
listener) is itself the outcome, whether it was called, how often and with what
are such things, and the test is behaviour: the declined order that must not
charge, the retry that calls three times, the mail that goes to this address. So
is a test that checks what the code did with the mock's answer. For a store of the
project's own, that it was called says nothing, but what it was given, or that a
refused order never reached it, is something the code decided.

```python
repo = Mock()
OrderService(repo).place(order)
repo.save.assert_called_once()   # and nothing about the order
```

```csharp
mailer.Setup(m => m.Send(It.IsAny<Email>())).Returns(true);
Assert.True(service.Notify(user));   // the mock's own answer
```

## 5. Cannot fail

No wrong change turns it red. Ask: is there any that does? It cannot fail only
where it stays green with the code it names made to raise, and also with that
code made to return a wrong value, or nothing. The question decides, never a list
of shapes. The usual shapes are a test that reads only what it wrote itself,
swallows the failure, never waits for the result, or is turned off everywhere,
not under a condition. A test that only a crash turns red can fail: it is class 1,
kept where not crashing is the promise, and otherwise a replace that names the
value it should read. A strict expected failure, which goes red when its known
defect is mended, is a defect pin and is kept. A test that reads source files runs
no code, and is class 1, 2 or 3, never this one.

```go
func TestConfig(t *testing.T) {
	c := Config{Port: 8080}
	if c.Port != 8080 { // reads its own value
		t.Fatal("port")
	}
}
```

```python
def test_run():
    try:
        run()
    except Exception:  # every failure is swallowed
        pass
```

## 6. Duplicate

It catches the same break as another test, never as another case of its own
table. Ask: which wrong change does it stop that the other lets through? Where
there is one, it is no duplicate. With an input the other lacks it is a merge;
with the same input, or one that adds nothing, a remove.

```python
def test_sum(): assert total([1, 2]) == 3
def test_total_works(): assert total([2, 1]) == 3   # another order: a merge
```

```rust
#[test] fn adds_one() { assert_eq!(inc(5), 6); }
#[test] fn increments_by_one() { assert_eq!(inc(5), 6); } // the same input: a remove
```

## The replacement procedure

How a Builder builds the rows of the audit. The table above names each row, the
criteria name each file.

1. On the spec's branch, before the first row, run the whole suite with the test
   command the Goal names, and quote the lines that show tests ran. Green is exit
   status 0 with output that shows it: a count of tests, or a pass line per
   package or task. Anything else is not green, and nothing starts. A run your own
   tool cut off is no result: run it again in a way the tool does not cut off.
2. One row at a time, in the table's order. A row that raises a question is
   parked in STATUS.md's open questions and moves no test until it is answered.
3. See the break caught. Plant the break the row names, the smallest wrong
   change to the source, then:
   - **replace**: run the new test, see it fail, quote the line.
   - **merge**: give the test that stays the duplicate's input as a case of its
     own, see that case fail, quote the line.
   - **an old test that goes**, by a remove, a merge or as the old half of a
     replace: name each break its assertions can catch, wrong behaviour and never
     a rewording it pins, and plant each in turn. It goes only where, for every
     break that turned it red, another test or the new one went red too; name
     them. One that stayed green under the break the row names has proved nothing
     yet. Where it alone caught a break, the row was wrong and the test stays.
4. Take each break out. `git diff` over the source prints nothing. A planted break
   is never committed.
5. Run the whole suite. Green, as step 1 says it: one commit carries the new or
   changed test, the old test's removal and their rows in the `test-map` block,
   with the lines that show tests ran in its message. Anything else: take the
   row's change back and leave the test as it was.
6. A row built otherwise than the table says, or not built, is told under
   Deviations in the Closing report. The table itself stands as approved: it is in
   the part of the spec that is hashed.

The rows of the map, in the ids of the criteria. The break of a removed test says
what was planted and what the test did, and is never `none`. A bar inside a name
or a break is written as the word or:

```text
f1 | added | tests/test_cart.py | test_total_adds_tax | the tax is ignored | red: assert 100 == 108
f1 | removed | tests/test_cart.py | test_total_no_crash | it caught neither the tax ignored nor total raising an error | backing: f1, audit row 3
f3 | changed | tests/test_sum.py | test_sum | the last item is dropped | backing: f3, audit row 8; red: assert 2 == 3
f3 | removed | tests/test_more.py | test_total_works | the last item is dropped, and test_sum went red too | backing: f3, audit row 8
f2 | removed | tests/test_routes.py | test_route_count | a route is dropped, and test_each_route_answers went red too | backing: f2, audit row 9
```

- A replace is two rows, the new test `added` and the old one `removed`.
- A merge is a `changed` row for the test that stays, since its lines moved, and a
  `removed` row for the duplicate. A changed row has no field for a failing line,
  so the line stands inside its backing.
- A remove is one `removed` row, which proves no criterion: its criterion is
  manual, or another row of the file proves it.
- A row not built takes a `kept` row for the old test, with the id of its
  criterion. Where the old test catches no break, the row says so in words:

  ```text
  f1 | kept | tests/test_cart.py | test_total_no_crash | catches nothing: total raising an error left it green |
  ```

- A snapshot, a golden file or a helper that moves with a test counts as a test
  file. It takes a row of its own path in the same form: `added`, `changed` or
  `removed`, and the test it belongs to. An added one ends in `red:` with the
  failing line of that test, since `backing:` is no evidence there.
- Each changed or removed test is listed under Deviations too, as the template
  asks.
