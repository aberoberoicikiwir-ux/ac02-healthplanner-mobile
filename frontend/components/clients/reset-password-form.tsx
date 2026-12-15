'use client'

import { Check, Copy, KeyRound } from 'lucide-react'
import { useActionState, useState } from 'react'
import { useFormStatus } from 'react-dom'
import { resetClientPasswordAction } from '@/app/(dashboard)/clients/[id]/actions'

function SubmitButton() {
  const { pending } = useFormStatus()

  return (
    <button type="submit" disabled={pending} className="btn-primary">
      <KeyRound size={16} />
      {pending ? 'Mereset...' : 'Reset password klien'}
    </button>
  )
}

export function ResetPasswordForm({
  clientId,
  username,
}: {
  clientId: number
  username: string
}) {
  const [state, formAction] = useActionState(resetClientPasswordAction, {
    error: null,
    result: null,
  })
  const [copied, setCopied] = useState(false)

  async function copyPassword() {
    if (!state.result) return
    try {
      await navigator.clipboard.writeText(state.result.temporaryPassword)
      setCopied(true)
      setTimeout(() => setCopied(false), 2000)
    } catch {
      // Clipboard tidak tersedia; password tetap tampil untuk disalin manual.
    }
  }

  return (
    <div className="space-y-3">
      <form action={formAction} className="flex flex-col gap-3">
        <input type="hidden" name="clientId" value={clientId} />
        <p className="text-xs text-text-muted">
          Username klien:{' '}
          <span className="font-semibold text-text-secondary">
            @{username}
          </span>
        </p>

        {state.error && (
          <p className="rounded-xl border border-danger/30 bg-danger/10 px-3 py-2 text-sm text-danger">
            {state.error}
          </p>
        )}

        <SubmitButton />
      </form>

      {state.result && (
        <div className="rounded-xl border border-success/30 bg-success/10 p-4 text-sm">
          <p className="font-semibold text-success">Password sementara baru</p>
          <p className="mt-1 text-xs text-text-muted">
            Untuk @{state.result.username}. Tampil sekali — berikan ke klien
            sekarang.
          </p>
          <div className="mt-3 flex items-center justify-between gap-3 rounded-lg border border-border bg-surface px-3 py-2">
            <code className="text-base font-semibold tracking-wide">
              {state.result.temporaryPassword}
            </code>
            <button
              type="button"
              onClick={copyPassword}
              className="inline-flex items-center gap-1.5 rounded-lg border border-border px-2.5 py-1.5 text-xs font-semibold text-text-secondary transition hover:bg-surface-alt"
            >
              {copied ? <Check size={14} /> : <Copy size={14} />}
              {copied ? 'Disalin' : 'Salin'}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
