// Edge case test
program EdgeCases
var
  x: integer;
  y: real;
  s: string;
begin
  x := 123;
  y := -1.23e-4;
  s := "A double quote "" inside";
  if x <> 0 then
    y := y mod 2.0; (* mod is for integer but lexer doesn't care *)
  write(s);
end.
