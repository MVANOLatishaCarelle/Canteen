import { useState, type FormEvent } from "react"
import { Modal } from "../ui/Modal"
import { TextField } from "../ui/Field"
import { Button } from "../ui/Button"
import { updateLunchPrice } from "../../api/settings"
import { extractErrorMessage } from "../../api/client"
import { formatAmount } from "../../lib/format"

interface LunchPriceModalProps {
  currentPrice: number | null
  onClose: () => void
  onSaved: (price: number, message: string) => void
  onError: (message: string) => void
}

export function LunchPriceModal({ currentPrice, onClose, onSaved, onError }: LunchPriceModalProps) {
  const [price, setPrice] = useState(currentPrice != null ? String(currentPrice) : "")
  const [submitting, setSubmitting] = useState(false)

  const handleSubmit = async (event: FormEvent) => {
    event.preventDefault()

    if (currentPrice != null && Number(price) === currentPrice) {
      onClose()
      return
    }

    setSubmitting(true)

    try {
      const { lunch_price } = await updateLunchPrice(Number(price))
      const saved = lunch_price ?? Number(price)
      onSaved(saved, `Le déjeuner est désormais à ${formatAmount(saved)}.`)
    } catch (err) {
      onError(extractErrorMessage(err, "Impossible d'enregistrer le prix du déjeuner."))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Modal open onClose={onClose} title="Prix du déjeuner">
      <form onSubmit={handleSubmit} className="space-y-4">
        <TextField
          label="Prix (BIF)"
          type="number"
          min={0}
          step="1"
          required
          autoFocus
          value={price}
          onChange={(event) => setPrice(event.target.value)}
          hint="L'employé reçoit tout le menu du jour pour ce prix. Les déjeuners déjà servis gardent leur montant."
        />

        <div className="flex justify-end gap-2 pt-2">
          <Button type="button" variant="outline" onClick={onClose} disabled={submitting}>
            Annuler
          </Button>
          <Button type="submit" loading={submitting}>
            Enregistrer
          </Button>
        </div>
      </form>
    </Modal>
  )
}
