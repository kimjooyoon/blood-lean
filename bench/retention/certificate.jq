def tuples: "[" + (map("(\(.[0]), \(.[1]))")|join(", ")) + "]";
.allocation as $opt |
.studies[0].rows as $a | .studies[1].rows as $b |
[range(8) as $i | [range(5) as $k | ($i+8*$k) as $j |
    [$a[$j].scale, ([$a[$j],$b[$j]]|map(.retypes+.revalues)|add)]]] as $cost |
[range(8) as $i | $cost[$i][] | select(.[0]==$opt.scales[$i])] as $pick |
"",
"namespace Retention",
"",
"def inputs : List (List Offer) := [",
($cost | map("  " + tuples)|join(",\n")),
"]",
"",
"def chosen : List Offer := \($pick|tuples)",
"def minima : List Nat := \($opt.penalties)",
"",
"theorem feasible : allowed inputs chosen = true ∧ units chosen = 32 ∧ work chosen = \($opt.repeats) := by decide",
"",
"theorem wtn (xs : List Offer) (h : allowed inputs xs = true) (budget : units xs ≤ 32) :",
"    \($opt.repeats) ≤ work xs := by",
"  rw [← feasible.2.2]",
"  exact optimal (p := \($opt.price)) (ys := minima) (by decide) (by decide) h budget",
"",
"end Retention"
