// Edge case test
program EdgeCases;
var
  x: integer;
  y: real;
  s: string;
begin
  x := 123;
  y := -1.23e-4;
  s := "A double quote "" inside";
  if x <> 0 then
    y := y + 2.0; (* mod is for integer, changed to + for real *)
  write(s);
end EdgeCases.
