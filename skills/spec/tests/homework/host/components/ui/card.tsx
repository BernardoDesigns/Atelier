import * as React from "react"

export function Card({ children }: { children: React.ReactNode }) {
  return <section className="card">{children}</section>
}

export function CardTitle({ children }: { children: React.ReactNode }) {
  return <h2 className="card-title">{children}</h2>
}
