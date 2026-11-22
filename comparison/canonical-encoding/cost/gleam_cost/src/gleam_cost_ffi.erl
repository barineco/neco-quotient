-module(gleam_cost_ffi).
-export([reductions/0, arguments/0, settle/0]).

reductions() ->
    {reductions, Count} = process_info(self(), reductions),
    Count.

arguments() ->
    [unicode:characters_to_binary(Argument) || Argument <- init:get_plain_arguments()].

settle() ->
    erlang:garbage_collect(),
    nil.
