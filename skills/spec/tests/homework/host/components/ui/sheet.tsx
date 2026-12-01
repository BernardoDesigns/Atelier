import * as React from "react"

type SheetProps = {
  open: boolean
  title: string
  onClose: () => void
  children: React.ReactNode
}

// A side sheet. It mounts hidden and the "sheet-in" and "sheet-out" transitions
// in atelier.motion.json drive the slide.
export function Sheet({ open, title, onClose, children }: SheetProps) {
  return (
    <aside className="sheet" data-open={open} aria-hidden={!open} aria-label={title}>
      <header>
        <h2>{title}</h2>
        <button onClick={onClose}>Close</button>
      </header>
      {children}
    </aside>
  )
}
