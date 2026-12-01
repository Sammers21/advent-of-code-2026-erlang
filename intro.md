# Erlang Intro & Advent of Code Cheat Sheet

A practical quick-start guide to Erlang (OTP 29), tailored for solving Advent of Code puzzles in this repo.

---

## 1. The Mental Model

If you are coming from imperative or object-oriented languages, five ideas unlock most of Erlang:

1. **Variables are immutable (single-assignment).**
   Once `X` is bound to `5`, you cannot reassign `X = 6`. Instead, compute a new variable (`X2 = X + 1`) or pass the new value to the next recursive call.
2. **`=` is pattern matching, not assignment.**
   `X = 5` binds `X` if it is unbound, or *asserts* that `X` already equals `5` (and crashes if it doesn't).
3. **Everything is an expression.**
   Every function, `case`, `if`, and block evaluates to the value of its last expression. There is no `return` keyword.
4. **Recursion & higher-order functions replace `for`/`while` loops.**
   You iterate by transforming collections (`lists:map/2`, `lists:foldl/3`, comprehensions) or calling a function recursively.
5. **Capitalization and punctuation have strict meanings:**
   - `Variables` start with an **Uppercase** letter (or `_` for ignored values like `_Lines`).
   - `atoms` (constants/tags/module names/function names) start with a **lowercase** letter (e.g., `ok`, `error`, `day01`).
   - Functions are identified by **`name/Arity`** — `foo/1` and `foo/2` are two completely different functions!

### The Three Punctuation Marks (Biggest Beginner Gotcha!)

Think of Erlang punctuation like English sentences:

| Symbol | Meaning | Where it goes |
|---|---|---|
| `,` (comma) | **"and then"** | Between expressions inside a function/branch body, or AND in guards |
| `;` (semicolon) | **"or"** | Between clauses of a function, `case`, or `if` |
| `.` (period) | **"done"** | Ends a module attribute, a full function definition, or a shell command |

Notice there is **no** trailing `,` or `;` right before `end` or `.`.

---

## 2. Compiling & Running Erlang

If `erl` / `erlc` aren't in your `PATH` yet, add Erlang's `bin` folder for your current PowerShell session (or add it to your Windows System PATH):

```powershell
$env:Path = "C:\Program Files\Erlang OTP\bin;$env:Path"
```

### Compiling & Running from PowerShell

```powershell
# Compile a module (creates day01.beam in the current directory, or use -o ebin)
erlc src\day01.erl

# Run a function non-interactively (e.g. day01:main/0)
erl -noshell -s day01 main -s init stop

# Or evaluate an arbitrary expression (escape \" inside '...' in PowerShell)
erl -noshell -eval 'io:format(\"~p~n\", [day01:part1()]), halt().'

# Run EUnit tests in a compiled module
erl -noshell -eval 'eunit:test(day01, [verbose]), halt().'
```

*(If you put `.beam` files in `ebin/`, pass `-pa ebin` to `erl` so it knows where to find them.)*

### Interactive Shell (`erl`)

The Erlang shell is the best way to experiment and run your solutions while learning. Remember to end every shell expression with `.`:

```erlang
1> 2 + 2.
4
2> c("src/day01").          % Compile and load src/day01.erl
{ok,day01}
3> day01:part1().           % Call an exported function
42
4> eunit:test(day01, [verbose]).  % Run EUnit tests
ok
5> f().                     % Forget all bound shell variables (super useful!)
ok
6> q().                     % Quit the shell
```

### Reading Puzzle Input Files

`file:read_file/1` reads an entire file as a **binary** (`{ok, Bin}`):

```erlang
{ok, Bin} = file:read_file("inputs/day01.txt"),
Lines = binary:split(string:trim(Bin, trailing), [<<"\r\n">>, <<"\n">>], [global]).
```

*(Using `[<<"\r\n">>, <<"\n">>]` handles both Windows and Unix line endings cleanly.)*

---

## 3. Anatomy of a Module

```erlang
-module(example).                 % Must match filename: example.erl
-export([double/1, greet/1]).     % Public functions: name/arity

% Single-line comment (often %% for doc comments)

double(X) ->
    X * 2.

%% Private helper (not listed in -export)
format_name(Name) ->
    <<"Hello, ", Name/binary>>.

greet(Name) ->
    Msg = format_name(Name),
    Msg.
```

---

## 4. Core Data Types

### Numbers

- **Integers** have arbitrary precision — no overflow on huge Advent of Code Part 2 answers!
- **Division gotcha:** `/` **always** returns a float (`6 / 2` -> `3.0`). Use `div` for integer division and `rem` for remainder:
  ```erlang
  7 div 2.   % 3
  7 rem 2.   % 1
  -7 rem 2.  % -1 (sign follows the dividend; for true modulo use ((X rem M) + M) rem M)
  ```
- **Other literals:** `1_000_000` (underscore separators), `16#FF` (hex = 255), `2#1010` (binary = 10), `$A` (ASCII code of `'A'` = 65).

### Atoms

Lightweight named constants (like symbols or enums):

```erlang
ok, error, true, false, north, south, todo, 'quoted atom'
```

### Booleans & Comparisons

- Short-circuiting operators (**use these by default**): `andalso`, `orelse`, `not`.
- Equality:
  - `=:=` and `=/=` — **strict** equality (`1 =:= 1.0` is `false`). Prefer these!
  - `==` and `/=` — numeric-coercing equality (`1 == 1.0` is `true`).
- Ordering: `<`, `=<`, `>`, `>=`.
  > **Gotcha:** Less-than-or-equal is **`=<`**, NOT `<=`! (`<=` is used in binary comprehensions.)

### Tuples

Fixed-size, contiguous containers with $O(1)$ element access. Great for coordinates, pairs, and tagged return values:

```erlang
Point = {3, 4},
{X, Y} = Point,             % Destructuring via pattern match
Result = {ok, 42},
element(1, Point).          % 3 (1-indexed!)
```

### Lists

Singly linked lists:

```erlang
Nums = [1, 2, 3],
[Head | Tail] = Nums,       % Head = 1, Tail = [2, 3]
NewNums = [0 | Nums].       % [0, 1, 2, 3] — O(1) prepend!
```

> **Performance rule:** Prepending `[Elem | List]` is $O(1)$. Appending `List ++ [Elem]` copies the whole left list ($O(N)$). When building a list in a loop/recursion, **prepend onto an accumulator and call `lists:reverse/1` at the end**.

### Binaries vs. Charlists (Huge Erlang Gotcha!)

Erlang has **two** string representations:

| Syntax | Type | What it really is |
|---|---|---|
| `"abc"` | **Charlist** | A linked list of character codepoints: `[97, 98, 99]` |
| `<<"abc">>` | **Binary** | Compact contiguous bytes (much faster & less memory) |

`file:read_file/1` gives you a **binary**, so working directly with binaries (rather than converting everything to charlists) is both idiomatic and fast.

Useful conversions & matching:

```erlang
binary_to_integer(<<"-42">>).        % -42
integer_to_binary(42).               % <<"42">>
binary_to_list(<<"abc">>).           % "abc" (which is [97, 98, 99])
list_to_binary("abc").               % <<"abc">>
byte_size(<<"hello">>).              % 5

%% Binary pattern matching (incredible for AoC input parsing!)
<<"R", Rest/binary>> = <<"R25">>,    % Rest = <<"25">>
<<Dir:8, Rest/binary>> = <<"L10">>,  % Dir = $L (76), Rest = <<"10">>
<<A:8, B:8>> = <<"XY">>.             % A = $X, B = $Y
```

### Maps

Key-value hash maps (any Erlang term can be a key, including tuples like `{Row, Col}`!):

```erlang
M0 = #{a => 1, {0, 0} => $#},        % Create with =>
M1 = M0#{b => 2},                    % Insert or overwrite with =>
M2 = M1#{a := 10},                   % Update existing key with := (crashes if missing!)

#{a := Val} = M2,                    % Pattern match a key (Val = 10)
maps:get(c, M2, 0),                  % Lookup with default value 0
maps:is_key(a, M2),                  % true
maps:update_with(a, fun(V) -> V + 1 end, 1, M2).  % Increment or default to 1
```

---

## 5. Pattern Matching, Guards & Branching

### Multi-Clause Functions

Instead of one big `if`/`else` chain, idiomatic Erlang puts different cases in **separate function clauses** (separated by `;`, ending with `.`). Clauses are tried **top to bottom**:

```erlang
move({X, Y}, $N) -> {X, Y - 1};
move({X, Y}, $S) -> {X, Y + 1};
move({X, Y}, $E) -> {X + 1, Y};
move({X, Y}, $W) -> {X - 1, Y}.
```

You can also match the same variable twice to assert equality:

```erlang
same(X, X) -> true;
same(_, _) -> false.
```

### Guards (`when`)

Guards add conditions to function or `case` clauses:

```erlang
classify(N) when N < 0 -> negative;
classify(0) -> zero;
classify(N) when N > 0, N rem 2 =:= 0 -> positive_even;
classify(N) when N > 0 -> positive_odd.
```

- Inside guards: `,` means **AND**, `;` means **OR** (or use `andalso` / `orelse`).
- Only side-effect-free built-in functions (BIFs) are allowed in guards (`is_integer/1`, `is_list/1`, `is_binary/1`, `is_map/1`, `length/1`, `byte_size/1`, `map_size/1`, `abs/1`, `rem`, `div`, etc.). You cannot call your own functions inside a guard.

### `case ... of ... end`

Your primary branching construct inside a function body:

```erlang
case maps:find(Key, Map) of
    {ok, Value} ->
        Value * 2;
    error ->
        0
end
```

### `if ... end`

Erlang's `if` is unusual: every branch must be a **guard expression**, and **one branch must match** (otherwise it crashes with `if_clause`). Use `true ->` as the fallback ("else"):

```erlang
Sign = if
    N > 0 -> 1;
    N < 0 -> -1;
    true  -> 0
end
```

In practice, `case` and multi-clause functions are usually clearer and more flexible than `if`.

---

## 6. Loops Without Loops: Recursion, `lists` & Comprehensions

### Recursion & Tail Recursion

Walking a list by matching `[]` (base case) and `[Head | Tail]` (recursive step):

```erlang
%% Simple (body-recursive) sum
sum([]) -> 0;
sum([H | T]) -> H + sum(T).

%% Tail-recursive sum (uses an accumulator; constant stack space)
sum_tr(List) -> sum_tr(List, 0).

sum_tr([], Acc) -> Acc;
sum_tr([H | T], Acc) -> sum_tr(T, Acc + H).
```

When building a result list tail-recursively, prepend and reverse at the base case:

```erlang
double_all(List) -> double_all(List, []).

double_all([], Acc) -> lists:reverse(Acc);
double_all([H | T], Acc) -> double_all(T, [H * 2 | Acc]).
```

### Anonymous Functions (`fun`)

```erlang
Double = fun(X) -> X * 2 end,
Double(21).                        % 42

%% Pass an existing function by reference:
lists:map(fun binary_to_integer/1, [<<"1">>, <<"2">>, <<"3">>]).
lists:map(fun lists:sum/1, [[1, 2], [3, 4]]).
```

### Essential `lists` Module Functions

You'll use these on almost every AoC day:

```erlang
lists:map(fun(X) -> X * 2 end, [1, 2, 3]).           % [2, 4, 6]
lists:filter(fun(X) -> X > 1 end, [1, 2, 3]).        % [2, 3]
lists:foldl(fun(X, Acc) -> Acc + X end, 0, [1, 2, 3]). % 6  (Note arg order: Elem, Acc!)
lists:flatmap(fun(X) -> [X, -X] end, [1, 2]).        % [1, -1, 2, -2]
lists:filtermap(fun(X) when X > 0 -> {true, X * 10}; (_) -> false end, [-1, 2]). % [20]

lists:seq(1, 5).                   % [1, 2, 3, 4, 5]
lists:enumerate([a, b, c]).        % [{1, a}, {2, b}, {3, c}]  (use enumerate(0, L) for 0-based!)
lists:zip([a, b], [1, 2]).         % [{a, 1}, {b, 2}]
lists:sort([3, 1, 2]).             % [1, 2, 3]
lists:sort(fun(A, B) -> A >= B end, [3, 1, 2]).  % Descending: [3, 2, 1]
lists:usort([3, 1, 2, 1]).         % Unique sorted: [1, 2, 3]
lists:sum([1, 2, 3]).              % 6
lists:max([3, 1, 2]).              % 3
lists:min([3, 1, 2]).              % 1
lists:any(fun(X) -> X > 5 end, [1, 6, 2]).       % true
lists:all(fun(X) -> X > 0 end, [1, 6, 2]).       % true
```

> **Careful with `lists:foldl/3`:** The callback signature is `fun(Element, Accumulator) -> NewAccumulator end` (element first, accumulator second!).

### Comprehensions

Often cleaner than chaining `map` and `filter`:

```erlang
%% List comprehension: [Expr || Generator, Filter, ...]
[X * X || X <- lists:seq(1, 5), X rem 2 =:= 1].
% [1, 9, 25]

%% Nested generators (great for pairs or grids)
[{R, C} || R <- lists:seq(0, 2), C <- lists:seq(0, 2)].

%% Binary generator (<=) iterates over bytes of a binary!
[Byte || <<Byte:8>> <= <<"abc">>].
% [97, 98, 99]

%% Map comprehension (iterating over a map with :=)
#{K => V * 2 || K := V <- #{a => 1, b => 2}, V > 1}.
% #{b => 4}
```

---

## 7. Standard Library Toolkit for Advent of Code

| Need | Module | Key functions |
|---|---|---|
| Split / slice binaries | `binary` | `split(Bin, <<" ">>, [global, trim_all])`, `at(Bin, Idx)` (0-based), `part(Bin, Pos, Len)`, `match/2` |
| Text trimming / splitting | `string` | `trim/1`, `lexemes(Bin, " ,")`, `to_integer/1` |
| Dictionaries / sparse grids / memoization | `maps` | `from_list/1`, `to_list/1`, `get/3`, `put/3`, `update_with/4`, `fold/3`, `filter/2`, `keys/1`, `values/1` |
| Visited sets (hash-based) | `sets` | `new/0`, `from_list/1`, `add_element/2`, `is_element/2`, `size/1`, `union/2`, `intersection/2` |
| BFS FIFO queue ($O(1)$ amortized) | `queue` | `new/0`, `from_list/1`, `in(Item, Q)`, `out(Q)` -> `{{value, Item}, Q2}` \| `{empty, Q}` |
| Priority queue (Dijkstra / A*) | `gb_sets` | `singleton({Dist, Node})`, `add/2`, `take_smallest/1`, `is_empty/1` |
| Regex extraction | `re` | `run(Bin, Pattern, [global, {capture, all_but_first, binary}])` |
| Math | `math` | `sqrt/1`, `pow/2`, `floor/1`, `ceil/1` (note: `math:pow/2` returns a float!) |
| Fast mutable table (if needed) | `ets` | `new/2`, `insert/2`, `lookup/2` |

---

## 8. Handy AoC Mini-Patterns

### Counting Frequencies

```erlang
counts(List) ->
    lists:foldl(
        fun(Item, Acc) ->
            maps:update_with(Item, fun(N) -> N + 1 end, 1, Acc)
        end,
        #{},
        List
    ).
```

### Parsing a Structured Binary Line

```erlang
%% Splitting on a separator:
%% <<"foo: 10, 20">>
[Label, Rest] = binary:split(Line, <<": ">>),
Nums = [binary_to_integer(N) || N <- binary:split(Rest, <<", ">>, [global])].

%% Extracting all signed integers with regex (great for messy AoC lines):
%% <<"move 3 from 1 to 2">> -> [3, 1, 2]
ints(Bin) ->
    case re:run(Bin, <<"-?[0-9]+">>, [global, {capture, all, binary}]) of
        nomatch -> [];
        {match, Matches} -> [binary_to_integer(N) || [N] <- Matches]
    end.
```

### Storing a 2D Grid in a Map (`#{{Row, Col} => Byte}`)

```erlang
parse_grid(Lines) ->
    maps:from_list([
        {{R, C}, Char}
        || {R, Line} <- lists:enumerate(0, Lines),
           {C, Char} <- lists:enumerate(0, binary_to_list(Line))
    ]).
```

Then neighbor lookups are just `maps:get({R + DR, C + DC}, Grid, out_of_bounds)` — no manual bounds checking needed!

---

## 9. Testing & Debugging

### EUnit Tests

Include `-include_lib("eunit/include/eunit.hrl").` at the top of your module. Any function ending in `_test()` is automatically discovered and run by `eunit:test(my_module, [verbose]).`:

```erlang
my_helper_test() ->
    ?assertEqual(4, double(2)),
    ?assertNotEqual(5, double(2)),
    ?assert(is_integer(double(2))).
```

### Printing Debug Output

Use `io:format/2` (note: arguments **must** be wrapped in a list `[...]`):

```erlang
io:format("X=~p, Str=~s, Num=~B~n", [X, <<"hi">>, 42]).
```

- `~p` — pretty-print any Erlang term (your best friend)
- `~w` — raw term representation (avoids charlist auto-printing!)
- `~s` — print string or binary without quotes
- `~B` — base-10 integer
- `~n` — newline

Inside EUnit tests, EUnit also gives you `?debugVal(Expr)` (prints `Expr = Value` and evaluates to `Value`) and `?debugFmt("x=~p", [X])`.

> **Charlist Printing Surprise:** If a list of integers happens to contain only printable ASCII codes (like `[65, 66, 67]` or `[50, 57]`), `~p` prints it as `"ABC"` or `"29"`! It is still a regular list of integers — print with `~w` if you want to see the raw numbers.

### Reading Common Errors

| Error | What it means | Common cause |
|---|---|---|
| `{badmatch, Val}` | Pattern match `=` failed | Reassigning an already-bound variable, or destructuring a different shape than returned |
| `function_clause` | No clause of a function matched the arguments | Missing base case (e.g., `[]`), wrong type (binary vs. charlist), or a guard returned `false` |
| `{case_clause, Val}` | No branch of `case` matched `Val` | Unhandled return value (e.g., `{error, _}` or `nomatch`) |
| `if_clause` | No guard in `if` evaluated to `true` | Missing `true ->` fallback branch |
| `badarith` | Bad arithmetic operation | Dividing by zero, or doing math on a non-number (e.g., `<<"5">> + 1`) |
| `badarg` | Invalid argument to a BIF/stdlib function | Passing a binary where a list is expected, or vice versa (e.g., `length(<<"abc">>)` instead of `byte_size/1`) |
| `undef` | Function doesn't exist | Typo in module/function name, wrong arity, or forgot to list it in `-export([...])` |
| `variable 'X' is unbound` | Compile error | Typo in variable name (remember capitalization!) |
| `variable 'X' is unsafe` | Compile error | Bound `X` in only one branch of `case`/`if` and used it afterward — return the value from `case` instead |

---

## 10. Official Docs Worth Bookmarking

- [Erlang/OTP Reference Manual](https://www.erlang.org/doc/system/reference_manual.html)
- [STDLIB Reference (`lists`, `maps`, `binary`, `sets`, `queue`, `string`)](https://www.erlang.org/doc/apps/stdlib/api-reference.html)
- [Learn You Some Erlang for Great Good!](https://learnyousomeerlang.com/content) — fun, readable book covering all core concepts
