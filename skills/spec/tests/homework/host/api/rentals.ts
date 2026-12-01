import { getRentals } from "../lib/data/rentals"

export async function GET() {
  return Response.json(getRentals())
}
