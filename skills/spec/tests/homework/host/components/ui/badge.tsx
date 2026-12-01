import * as React from "react"

type BadgeProps = { tone?: "neutral" | "warn"; children: React.ReactNode }

export function Badge({ tone = "neutral", children }: BadgeProps) {
  return <span className={`badge badge-${tone}`}>{children}</span>
}
