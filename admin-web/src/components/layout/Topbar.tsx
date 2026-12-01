export function Topbar({ title, description }: { title: string; description?: string }) {
  const today = new Date().toLocaleDateString("fr-FR", {
    weekday: "long",
    day: "numeric",
    month: "long",
  })

  return (
    <header className="flex items-center justify-between border-b border-ink-200/70 bg-white/80 px-8 py-5 backdrop-blur-sm">
      <div>
        <h1 className="text-xl font-bold text-ink-900">{title}</h1>
        {description && <p className="mt-0.5 text-sm text-ink-500">{description}</p>}
      </div>
      <span className="text-sm capitalize text-ink-500">{today}</span>
    </header>
  )
}
