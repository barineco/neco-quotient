import NecoQuotient.Observation
import NecoQuotient.Blocks

namespace NecoQuotient

universe u v w

variable {X : Type u} {K : Type w} {W : Type v}

structure KeyedBlocks (K : Type w) (W : Type v) where
  entries : List (K × W)
  distinct : (entries.map Prod.fst).Nodup

inductive Applied (K : Type w) (W : Type v) where
  | value (w : W)
  | residual (key : K)

def lookupEntry [DecidableEq K] : List (K × W) → K → Option W
  | [], _ => none
  | (k', w) :: rest, k => if k' = k then some w else lookupEntry rest k

def KeyedBlocks.apply [DecidableEq K] (Q : KeyedBlocks K W) (k : K) : Applied K W :=
  match lookupEntry Q.entries k with
  | some w => .value w
  | none => .residual k

def KeyedBlocks.blocks (Q : KeyedBlocks K W) (key : X → K) : List (Block X W) :=
  Q.entries.map (fun e => { region := fun x => key x = e.1, value := e.2 })

def firstDuplicate [DecidableEq K] (seen : List K) : List (K × W) → Option K
  | [] => none
  | (k, _) :: rest => if k ∈ seen then some k else firstDuplicate (k :: seen) rest

private theorem firstDuplicate_eq_none_iff [DecidableEq K] (entries : List (K × W)) : ∀ (seen : List K), firstDuplicate seen entries = none ↔ ((entries.map Prod.fst).Nodup ∧ ∀ k, k ∈ entries.map Prod.fst → k ∉ seen) := by
  induction entries with
  | nil =>
    intro seen
    simp [firstDuplicate]
  | cons e rest ih =>
    intro seen
    obtain ⟨k, w⟩ := e
    have e1 : firstDuplicate seen ((k, w) :: rest) = if k ∈ seen then some k else firstDuplicate (k :: seen) rest := rfl
    rw [e1, List.map_cons]
    by_cases hk : k ∈ seen
    · rw [if_pos hk]
      constructor
      · intro h
        cases h
      · rintro ⟨_, h3⟩
        exact absurd hk (h3 k (by simp))
    · rw [if_neg hk, ih (k :: seen)]
      constructor
      · rintro ⟨hn, h3⟩
        refine ⟨List.nodup_cons.mpr ⟨fun hm => h3 k hm (by simp), hn⟩, ?_⟩
        intro k' hk'
        rcases List.mem_cons.mp hk' with rfl | hk'
        · exact hk
        · exact fun hs => h3 k' hk' (List.mem_cons_of_mem _ hs)
      · rintro ⟨hn, h3⟩
        have hn' := List.nodup_cons.mp hn
        refine ⟨hn'.2, ?_⟩
        intro k' hk' hs
        rcases List.mem_cons.mp hs with rfl | hs'
        · exact hn'.1 hk'
        · exact h3 k' (List.mem_cons_of_mem _ hk') hs'

def keyedBlocksOf [DecidableEq K] (entries : List (K × W)) : Except K (KeyedBlocks K W) :=
  match h : firstDuplicate [] entries with
  | some k => .error k
  | none => .ok { entries := entries, distinct := ((firstDuplicate_eq_none_iff entries []).mp h).1 }

private theorem keyedBlocksOf_of_none [DecidableEq K] (entries : List (K × W)) (hn : (entries.map Prod.fst).Nodup) (h : firstDuplicate [] entries = none) : keyedBlocksOf entries = .ok { entries := entries, distinct := hn } := by
  unfold keyedBlocksOf
  split
  · rename_i k hk
    rw [h] at hk
    cases hk
  · rfl

private theorem keyedBlocksOf_of_some [DecidableEq K] (entries : List (K × W)) (k : K) (h : firstDuplicate [] entries = some k) : keyedBlocksOf entries = .error k := by
  unfold keyedBlocksOf
  split
  · rename_i k' hk'
    rw [h] at hk'
    injection hk' with hk'
    rw [hk']
  · rename_i hk'
    rw [h] at hk'
    cases hk'

private theorem lookupEntry_eq_some_iff [DecidableEq K] (entries : List (K × W)) (k : K) (w : W) : (entries.map Prod.fst).Nodup → (lookupEntry entries k = some w ↔ (k, w) ∈ entries) := by
  induction entries with
  | nil => intro _; simp [lookupEntry]
  | cons e rest ih =>
    intro hn
    obtain ⟨k', w'⟩ := e
    rw [List.map_cons, List.nodup_cons] at hn
    have e1 : lookupEntry ((k', w') :: rest) k = if k' = k then some w' else lookupEntry rest k := rfl
    rw [e1]
    by_cases hk : k' = k
    · rw [if_pos hk]
      constructor
      · intro h
        injection h with h
        subst h
        subst hk
        simp
      · intro hm
        rcases List.mem_cons.mp hm with hm | hm
        · injection hm with _ h2
          rw [h2]
        · exact absurd (List.mem_map.mpr ⟨(k, w), hm, hk.symm⟩) hn.1
    · rw [if_neg hk, ih hn.2]
      constructor
      · exact List.mem_cons_of_mem _
      · intro hm
        rcases List.mem_cons.mp hm with hm | hm
        · injection hm with h1 _
          exact absurd h1.symm hk
        · exact hm

private theorem lookupEntry_eq_none_iff [DecidableEq K] (entries : List (K × W)) (k : K) : lookupEntry entries k = none ↔ ∀ w, (k, w) ∉ entries := by
  induction entries with
  | nil => simp [lookupEntry]
  | cons e rest ih =>
    obtain ⟨k', w'⟩ := e
    have e1 : lookupEntry ((k', w') :: rest) k = if k' = k then some w' else lookupEntry rest k := rfl
    rw [e1]
    by_cases hk : k' = k
    · rw [if_pos hk]
      constructor
      · intro h
        cases h
      · intro h
        exact (h w' (by subst hk; simp)).elim
    · rw [if_neg hk, ih]
      constructor
      · intro h w hm
        rcases List.mem_cons.mp hm with hm | hm
        · injection hm with h1 _
          exact hk h1.symm
        · exact h w hm
      · intro h w hm
        exact h w (List.mem_cons_of_mem _ hm)

theorem apply_value_iff [DecidableEq K] (Q : KeyedBlocks K W) (key : X → K) (x : X) (w : W) : Q.apply (key x) = .value w ↔ ∃ b, b ∈ Q.blocks key ∧ b.region x ∧ b.value = w := by
  unfold KeyedBlocks.apply
  constructor
  · intro h
    cases hl : lookupEntry Q.entries (key x) with
    | none => rw [hl] at h; cases h
    | some w' =>
      rw [hl] at h
      have hw : w' = w := by cases h; rfl
      subst hw
      have hm := (lookupEntry_eq_some_iff Q.entries (key x) w' Q.distinct).mp hl
      exact ⟨_, List.mem_map.mpr ⟨(key x, w'), hm, rfl⟩, rfl, rfl⟩
  · rintro ⟨b, hb, hr, hv⟩
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp hb
    have hr' : key x = e.1 := hr
    have hv' : e.2 = w := hv
    have hm : (key x, w) ∈ Q.entries := by
      rw [hr', ← hv']
      exact he
    rw [(lookupEntry_eq_some_iff Q.entries (key x) w Q.distinct).mpr hm]

theorem apply_residual_iff [DecidableEq K] (Q : KeyedBlocks K W) (key : X → K) (x : X) : Q.apply (key x) = .residual (key x) ↔ ∀ b, b ∈ Q.blocks key → ¬ b.region x := by
  unfold KeyedBlocks.apply
  constructor
  · intro h b hb hr
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp hb
    have hr' : key x = e.1 := hr
    have hm : (key x, e.2) ∈ Q.entries := by
      rw [hr']
      exact he
    have hn := (lookupEntry_eq_none_iff Q.entries (key x)).mp
    cases hl : lookupEntry Q.entries (key x) with
    | none => exact hn hl e.2 hm
    | some w' => rw [hl] at h; cases h
  · intro h
    cases hl : lookupEntry Q.entries (key x) with
    | none => rfl
    | some w' =>
      have hm := (lookupEntry_eq_some_iff Q.entries (key x) w' Q.distinct).mp hl
      exact absurd rfl (h _ (List.mem_map.mpr ⟨(key x, w'), hm, rfl⟩))

theorem apply_congr [DecidableEq K] (Q : KeyedBlocks K W) (key : X → K) {x y : X} (h : key x = key y) : Q.apply (key x) = Q.apply (key y) := by
  rw [h]

theorem apply_congr_obsEquiv [DecidableEq K] (Q : KeyedBlocks K W) (key : X → K) {x y : X} (h : ObsEquiv [key] x y) : Q.apply (key x) = Q.apply (key y) :=
  apply_congr Q key (h key (List.mem_singleton.mpr rfl))

theorem blocks_region_classBlock (Q : KeyedBlocks K W) (key : X → K) : ∀ b, b ∈ Q.blocks key → ∀ r, b.region r → b.region = (classBlock [key] r).region := by
  intro b hb r hr
  obtain ⟨e, _, rfl⟩ := List.mem_map.mp hb
  have hr' : key r = e.1 := hr
  funext y
  apply propext
  constructor
  · intro hy
    have hy' : key y = e.1 := hy
    intro o ho
    rw [List.mem_singleton.mp ho, hr', hy']
  · intro hy
    show key y = e.1
    rw [← hr']
    exact (hy key (List.mem_singleton.mpr rfl)).symm

theorem keyedBlocksOf_ok_iff [DecidableEq K] (entries : List (K × W)) : ((∃ Q, keyedBlocksOf entries = .ok Q) ↔ (entries.map Prod.fst).Nodup) ∧ (∀ Q, keyedBlocksOf entries = .ok Q → Q.entries = entries) := by
  refine ⟨⟨?_, ?_⟩, ?_⟩
  · rintro ⟨Q, hQ⟩
    rcases hd : firstDuplicate [] entries with _ | k
    · exact ((firstDuplicate_eq_none_iff entries []).mp hd).1
    · rw [keyedBlocksOf_of_some entries k hd] at hQ
      cases hQ
  · intro hn
    have hd : firstDuplicate [] entries = none := (firstDuplicate_eq_none_iff entries []).mpr ⟨hn, by simp⟩
    exact ⟨_, keyedBlocksOf_of_none entries hn hd⟩
  · intro Q hQ
    rcases hd : firstDuplicate [] entries with _ | k
    · have hn := ((firstDuplicate_eq_none_iff entries []).mp hd).1
      rw [keyedBlocksOf_of_none entries hn hd] at hQ
      injection hQ with hQ
      subst hQ
      rfl
    · rw [keyedBlocksOf_of_some entries k hd] at hQ
      cases hQ

end NecoQuotient
