-module(day1).
-export([main/0]).

main() ->
    {ok, FileLines} = file:read_file("inputs/day1_part1.txt"),
    Lines = binary:split(FileLines, [<<"\n">>, <<"\r\n">>], [global, trim_all]),
    Grouped = lists:foldl(
        fun(Item, Acc) ->
            maps:update_with(Item, fun(N) -> N + 1 end, 1, Acc)
        end,
        #{},
        Lines
    ),
    Pairs = maps:to_list(Grouped),
    Sorted = lists:sort(fun({_, V1}, {_, V2}) -> V1 >= V2 end, Pairs),
    Top3 = lists:sublist(Sorted, 3),
    Nums = [binary_to_integer(K) || {K, _} <- Top3],
    Mult = lists:foldl(fun(N, Acc) -> N * Acc end, 1, Nums),
    io:format("~p~n", [Mult]).

