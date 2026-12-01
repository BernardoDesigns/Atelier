"use client"
import * as React from "react"
import { Card, CardTitle } from "@/components/ui/card"
import { Switch } from "@/components/ui/switch"
import { Button } from "@/components/ui/button"

// The page is always in exactly one of these.
type Status = "loading" | "ready" | "saving" | "error"

export default function SettingsPage() {
  const [status, setStatus] = React.useState<Status>("loading")
  const [overdueEmail, setOverdueEmail] = React.useState(true)
  const [dailyDigest, setDailyDigest] = React.useState(false)

  React.useEffect(() => {
    setStatus("ready")
  }, [])

  if (status === "loading") return <p className="muted">Loading settings</p>
  if (status === "error") {
    return (
      <Card>
        <CardTitle>Could not load settings</CardTitle>
        <Button onClick={() => setStatus("loading")}>Try again</Button>
      </Card>
    )
  }

  return (
    <Card>
      <CardTitle>Desk settings</CardTitle>
      <Switch label="Email me about overdue rentals" checked={overdueEmail} disabled={status === "saving"} onChange={setOverdueEmail} />
      <Switch label="Daily digest" checked={dailyDigest} disabled={status === "saving"} onChange={setDailyDigest} />
      <Button disabled={status === "saving"} onClick={() => setStatus("saving")}>
        {status === "saving" ? "Saving" : "Save"}
      </Button>
    </Card>
  )
}
