import NecoQuotient.Observation
import NecoQuotient.Congruence
import NecoQuotient.Judgment
import NecoQuotient.Application
import NecoQuotient.Refinement

namespace NecoQuotient

universe u v

inductive FnTerm : Type u → Type u → Type (u + 1) where
  | id : FnTerm X X
  | external : (X → Y) → FnTerm X Y
  | comp : FnTerm X Y → FnTerm Y Z → FnTerm X Z
  | mapFst : FnTerm X₁ Y₁ → FnTerm (X₁ × X₂) (Y₁ × X₂)
  | mapSnd : FnTerm X₂ Y₂ → FnTerm (X₁ × X₂) (X₁ × Y₂)
  | liftValue {R : Type u} : FnTerm X Y → FnTerm X (Applied R Y)
  | dispatch {K I : Type u} [DecidableEq K]
      (key : X → K) (table : KeyedBlocks K I) (branch : I → FnTerm X Y) : FnTerm X (Applied K Y)
  | andThen {R : Type u} : FnTerm X (Applied R Y) → FnTerm Y (Applied R Z) → FnTerm X (Applied R Z)

def FnTerm.eval : FnTerm X Y → X → Y
  | .id, x => x
  | .external f, x => f x
  | .comp f g, x => g.eval (f.eval x)
  | .mapFst f, (x₁, x₂) => (f.eval x₁, x₂)
  | .mapSnd g, (x₁, x₂) => (x₁, g.eval x₂)
  | .liftValue f, x => .value (f.eval x)
  | @FnTerm.dispatch _ _ _ _ _ key table branch, x =>
      match table.apply (key x) with
      | .value i => .value ((branch i).eval x)
      | .residual k => .residual k
  | .andThen f g, x =>
      match f.eval x with
      | .value y => g.eval y
      | .residual r => .residual r

def PreservesOn {X Y : Type u} {V : Type v} (W : X → Prop) (D : ObservationFamily Y V)
    (t t' : FnTerm X Y) : Prop :=
  ∀ x, W x → ObsEquiv D (t.eval x) (t'.eval x)

def Preserves {X Y : Type u} {V : Type v} (D : ObservationFamily Y V)
    (t t' : FnTerm X Y) : Prop :=
  PreservesOn (fun _ => True) D t t'

section Preservation

variable {X Y Z U X₁ X₂ Y₁ Y₂ K I R : Type u} {V : Type v}

theorem PreservesOn.refl (W : X → Prop) (D : ObservationFamily Y V) (t : FnTerm X Y) :
    PreservesOn W D t t :=
  fun x _ => ObsEquiv.refl D (t.eval x)

theorem PreservesOn.symm {W : X → Prop} {D : ObservationFamily Y V} {t t' : FnTerm X Y}
    (h : PreservesOn W D t t') : PreservesOn W D t' t :=
  fun x hx => ObsEquiv.symm (h x hx)

theorem PreservesOn.trans {W : X → Prop} {D : ObservationFamily Y V} {t1 t2 t3 : FnTerm X Y}
    (h12 : PreservesOn W D t1 t2) (h23 : PreservesOn W D t2 t3) : PreservesOn W D t1 t3 :=
  fun x hx => ObsEquiv.trans (h12 x hx) (h23 x hx)

theorem comp_id_left (W : X → Prop) (D : ObservationFamily Y V) (t : FnTerm X Y) :
    PreservesOn W D (.comp .id t) t :=
  fun x _ => ObsEquiv.refl D (t.eval x)

theorem comp_id_right (W : X → Prop) (D : ObservationFamily Y V) (t : FnTerm X Y) :
    PreservesOn W D (.comp t .id) t :=
  fun x _ => ObsEquiv.refl D (t.eval x)

theorem comp_assoc_preserves (W : X → Prop) (D : ObservationFamily U V)
    (f : FnTerm X Y) (g : FnTerm Y Z) (h : FnTerm Z U) :
    PreservesOn W D (.comp (.comp f g) h) (.comp f (.comp g h)) :=
  fun x _ => ObsEquiv.refl D (h.eval (g.eval (f.eval x)))

theorem andThen_assoc_preserves (W : X → Prop) (D : ObservationFamily (Applied R U) V)
    (f : FnTerm X (Applied R Y)) (g : FnTerm Y (Applied R Z)) (h : FnTerm Z (Applied R U)) :
    PreservesOn W D (.andThen (.andThen f g) h) (.andThen f (.andThen g h)) := by
  intro x _
  change ObsEquiv D
    (match (match f.eval x with | .value y => g.eval y | .residual r => .residual r) with
      | .value z => h.eval z
      | .residual r => .residual r)
    (match f.eval x with
      | .value y => match g.eval y with | .value z => h.eval z | .residual r => .residual r
      | .residual r => .residual r)
  cases f.eval x with
  | residual r => exact ObsEquiv.refl D (.residual r)
  | value y => exact ObsEquiv.refl D (match g.eval y with | .value z => h.eval z | .residual r => .residual r)

theorem dispatch_andThen_value_preserves [DecidableEq K] (W : X → Prop)
    (D : ObservationFamily (Applied K Z) V) (key : X → K) (table : KeyedBlocks K I)
    (branch : I → FnTerm X Y) (g : FnTerm Y Z) :
    PreservesOn W D
      (.andThen (.dispatch key table branch) (.liftValue g))
      (.dispatch key table (fun i => .comp (branch i) g)) := by
  intro x _
  simp only [FnTerm.eval]
  cases table.apply (key x) with
  | value i => exact ObsEquiv.refl D (Applied.value (g.eval ((branch i).eval x)))
  | residual k => exact ObsEquiv.refl D (Applied.residual k)

theorem dispatch_select_preserves [DecidableEq K] (W : X → Prop)
    (D : ObservationFamily (Applied K Y) V) (key : X → K) (table : KeyedBlocks K I)
    (branch : I → FnTerm X Y) (i : I) (h : ∀ x, W x → table.apply (key x) = .value i) :
    PreservesOn W D (.dispatch key table branch) (.liftValue (branch i)) := by
  intro x hx
  simp only [FnTerm.eval, h x hx]
  exact ObsEquiv.refl D (Applied.value ((branch i).eval x))

theorem commute_independent_preserves (W : X₁ × X₂ → Prop)
    (D : ObservationFamily (Y₁ × Y₂) V) (f : FnTerm X₁ Y₁) (g : FnTerm X₂ Y₂) :
    PreservesOn W D (.comp (.mapFst f) (.mapSnd g)) (.comp (.mapSnd g) (.mapFst f)) := by
  rintro ⟨x₁, x₂⟩ _
  exact ObsEquiv.refl D (f.eval x₁, g.eval x₂)

theorem comp_left_preserves {W : X → Prop} {D : ObservationFamily Z V}
    {f f' : FnTerm X Y} (g : FnTerm Y Z) (h : PreservesOn W (pullback g.eval D) f f') :
    PreservesOn W D (.comp f g) (.comp f' g) :=
  fun x hx => respects_pullback g.eval D (h x hx)

theorem comp_right_preserves {W : X → Prop} {W' : Y → Prop} {D : ObservationFamily Z V}
    (f : FnTerm X Y) {g g' : FnTerm Y Z} (hw : ∀ x, W x → W' (f.eval x))
    (h : PreservesOn W' D g g') : PreservesOn W D (.comp f g) (.comp f g') :=
  fun x hx => h (f.eval x) (hw x hx)

theorem andThen_residual_short_circuit (f : FnTerm X (Applied R Y))
    (g : FnTerm Y (Applied R Z)) (x : X) (r : R) (h : f.eval x = .residual r) :
    (FnTerm.andThen f g).eval x = .residual r := by
  change (match f.eval x with | .value y => g.eval y | .residual r' => .residual r') = .residual r
  rw [h]

theorem preservesOn_iff_obsEquiv (W : X → Prop) (D : ObservationFamily Y V) (t t' : FnTerm X Y) :
    PreservesOn W D t t' ↔ ∀ x, W x → ObsEquiv D (t.eval x) (t'.eval x) :=
  Iff.rfl

theorem preservesOn_nontrivial_quotient :
    ∃ (D : ObservationFamily Bool Unit) (t t' : FnTerm Unit Bool),
      PreservesOn (fun _ => True) D t t' ∧ ∃ x, t.eval x ≠ t'.eval x := by
  refine ⟨[fun _ => ()], .external (fun _ => true), .external (fun _ => false), ?_, (), ?_⟩
  · intro _ _ o _
    rfl
  · intro h
    cases h

theorem transform_final_observation {W : X → Prop} {D : ObservationFamily Y V}
    {t t' : FnTerm X Y} (h : PreservesOn W D t t') (x : X) (hx : W x) :
    q D (t.eval x) = lift t'.eval D (q (pullback t'.eval D) x) :=
  (Quotient.sound (h x hx)).trans (commute t'.eval D x)

theorem transform_pullback_equiv {W : X → Prop} {D : ObservationFamily Y V}
    {t t' : FnTerm X Y} (h : PreservesOn W D t t') {x y : X} (hx : W x) (hy : W y) :
    ObsEquiv (pullback t.eval D) x y ↔ ObsEquiv (pullback t'.eval D) x y := by
  constructor
  · intro hxy o' ho'
    obtain ⟨o, ho, rfl⟩ := List.mem_map.mp ho'
    have h1 : o (t'.eval x) = o (t.eval x) := (h x hx o ho).symm
    have h2 : o (t.eval x) = o (t.eval y) := hxy (o ∘ t.eval) (List.mem_map.mpr ⟨o, ho, rfl⟩)
    have h3 : o (t.eval y) = o (t'.eval y) := h y hy o ho
    exact h1.trans (h2.trans h3)
  · intro hxy o' ho'
    obtain ⟨o, ho, rfl⟩ := List.mem_map.mp ho'
    have h1 : o (t.eval x) = o (t'.eval x) := h x hx o ho
    have h2 : o (t'.eval x) = o (t'.eval y) := hxy (o ∘ t'.eval) (List.mem_map.mpr ⟨o, ho, rfl⟩)
    have h3 : o (t'.eval y) = o (t.eval y) := (h y hy o ho).symm
    exact h1.trans (h2.trans h3)

theorem dispatch_residual_iff [DecidableEq K] (key : X → K) (table : KeyedBlocks K I)
    (branch : I → FnTerm X Y) (x : X) :
    (FnTerm.dispatch key table branch).eval x = .residual (key x) ↔
      ∀ b, b ∈ table.blocks key → ¬ b.region x := by
  rw [← apply_residual_iff table key x]
  simp only [FnTerm.eval]
  cases table.apply (key x) with
  | value i =>
    constructor
    · intro h; cases h
    · intro h; cases h
  | residual k =>
    constructor
    · intro h; injection h with hk; rw [hk]
    · intro h; injection h with hk; rw [hk]

theorem transform_undetermined_iff {W : X → Prop} {D : ObservationFamily Y Judgment}
    {t t' : FnTerm X Y} (h : PreservesOn W D t t') {x : X} (hx : W x)
    {o : Y → Judgment} (ho : o ∈ D) :
    o (t.eval x) = .undetermined ↔ o (t'.eval x) = .undetermined := by
  have heq : o (t.eval x) = o (t'.eval x) := h x hx o ho
  rw [heq]

theorem transform_refines_determined {W : X → Prop} {D D' : ObservationFamily Y Judgment}
    {t t' : FnTerm X Y} (hRef : ObservationFamilyRefines D D') (hP : PreservesOn W D t t')
    {x : X} (hx : W x) {o : Y → Judgment} (ho : o ∈ D) (hdet : o (t'.eval x) ≠ .undetermined) :
    ∃ o', o' ∈ D' ∧ o' (t.eval x) = o (t'.eval x) := by
  have heq : o (t.eval x) = o (t'.eval x) := hP x hx o ho
  have hdet' : o (t.eval x) ≠ .undetermined := by
    rw [heq]
    exact hdet
  obtain ⟨o', ho', hval⟩ := observationFamilyRefines_determined_preserved hRef ho hdet'
  exact ⟨o', ho', hval.trans heq⟩

theorem branch_prune_unsound_without_domain :
    ∃ (table : KeyedBlocks Bool Bool) (branch : Bool → FnTerm Bool Nat)
      (D : ObservationFamily (Applied Bool Nat) (Applied Bool Nat)),
      ¬ Preserves D (.dispatch id table branch) (.liftValue (branch true)) := by
  let table : KeyedBlocks Bool Bool :=
    { entries := [(true, true)], distinct := by decide }
  let branch : Bool → FnTerm Bool Nat :=
    fun _ => .external (fun _ => 0)
  refine ⟨table, branch, [id], ?_⟩
  intro h
  have hfalse := h false trivial id (List.mem_singleton.mpr rfl)
  simp only [FnTerm.eval, id] at hfalse
  have happ : table.apply false = .residual false := rfl
  rw [happ] at hfalse
  cases hfalse

theorem determined_to_undetermined_not_preserves (s : Sign) :
    ¬ Preserves (D := [id])
      (.external (fun (_ : Unit) => Judgment.determined s))
      (.external (fun (_ : Unit) => Judgment.undetermined)) := by
  intro h
  have heq := h () trivial id (List.mem_singleton.mpr rfl)
  cases heq

end Preservation

end NecoQuotient
