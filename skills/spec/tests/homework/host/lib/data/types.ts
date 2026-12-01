export type Rental = {
  id: string
  customerName: string
  itemName: string
  dueDate: string // ISO date, yyyy-mm-dd
  status: "out" | "returned"
  deskNote?: string
}
