import seed from "./fixtures/rentals.json"
import type { Rental } from "./types"

export function getRentals(): Rental[] {
  return seed as Rental[]
}
