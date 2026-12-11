"use client";

import { useCallback, useEffect, useState } from 'react';
import { useSession } from 'next-auth/react';
import type { MembershipSettings } from '@/lib/membership';
import { useMembership } from '@/components/MembershipProvider';

// 관리자: 입찰 관리 (길드 소속은 디스코드 역할로 관리하므로 여기서는 신규 입찰 일시 중지만)
export default function BiddingAdminPage() {
  const { data: session, status } = useSession();
  const membership = useMembership();
  const isAdmin = session?.user?.isAdmin === true;
  const [settings, setSettings] = useState<MembershipSettings | null>(null);
  const [reason, setReason] = useState('');
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  const load = useCallback(async () => {
    try {
      const res = await fetch('/api/admin/bidding', { cache: 'no-store' });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || '설정을 불러오지 못했습니다.');
      setSettings(data.settings);
    } catch (e) {
      setError(e instanceof Error ? e.message : '설정을 불러오지 못했습니다.');
    }
  }, []);

  useEffect(() => { if (isAdmin) void load(); }, [isAdmin, load]);

  const toggle = async () => {
    if (!settings) return;
    const paused = !settings.bidding_paused;
    setError('');
    setMessage('');
    if (!reason.trim()) { setError('사유를 입력해주세요.'); return; }
    if (!confirm(paused ? '세계수·크랙 모두 신규 입찰을 일시 중지할까요?' : '신규 입찰을 다시 허용할까요?')) return;
    setBusy(true);
    try {
      const res = await fetch('/api/admin/bidding', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ paused, reason }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || '변경하지 못했습니다.');
      setSettings(data.settings);
      setReason('');
      setMessage(paused ? '신규 입찰을 일시 중지했습니다.' : '신규 입찰을 다시 허용했습니다.');
      void membership.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : '변경하지 못했습니다.');
    } finally {
      setBusy(false);
    }
  };

  if (status === 'loading') return <p className="py-16 text-center text-gray-600">로그인 확인 중...</p>;
  if (!isAdmin) return <p className="py-16 text-center text-gray-600">관리자만 이용할 수 있습니다.</p>;

  const paused = settings?.bidding_paused === true;
  return (
    <div className="mx-auto max-w-2xl space-y-6 px-4 py-8 sm:px-6">
      <div>
        <h1 className="text-2xl font-bold text-gray-900">입찰 관리</h1>
        <p className="mt-1 text-sm text-gray-500">
          길드 소속은 디스코드 서버 역할(세계수 / 크랙)로 정해지고, 입찰 닉네임은 디스코드 서버 닉네임이 사용됩니다.
          길드원 추가·제외는 디스코드에서 역할을 주거나 빼면 몇 분 안에 반영됩니다.
        </p>
      </div>

      <section className="space-y-4 rounded-2xl border border-gray-200 bg-white p-5">
        <div className="flex items-center justify-between gap-3">
          <h2 className="text-lg font-bold text-gray-900">신규 입찰</h2>
          {settings && (
            <span className={`rounded-full px-3 py-1 text-xs font-bold ${paused ? 'bg-red-50 text-red-700' : 'bg-emerald-50 text-emerald-700'}`}>
              {paused ? '일시 중지됨' : '정상 진행 중'}
            </span>
          )}
        </div>
        <p className="text-sm text-gray-600">일시 중지하면 세계수·크랙 모두 새 입찰을 받지 않습니다. 기존 입찰과 정정 처리는 그대로 됩니다.</p>
        <label className="block text-sm font-medium text-gray-700">
          사유 <span className="font-normal text-gray-400">(변경 기록에 남습니다)</span>
          <input
            value={reason}
            onChange={(e) => setReason(e.target.value.slice(0, 1000))}
            placeholder={paused ? '예: 점검 완료' : '예: 아이템 가격 오류로 점검'}
            className="mt-2 w-full rounded-xl border border-gray-300 px-3 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </label>
        {error && <p className="text-sm text-red-600" role="alert">{error}</p>}
        {message && <p className="text-sm text-emerald-700" role="status">{message}</p>}
        <div className="flex justify-end">
          <button
            type="button"
            onClick={toggle}
            disabled={!settings || busy}
            className={`rounded-xl px-5 py-2.5 text-sm font-bold text-white disabled:opacity-50 ${paused ? 'bg-emerald-600 hover:bg-emerald-700' : 'bg-red-600 hover:bg-red-700'}`}
          >
            {busy ? '처리 중...' : paused ? '신규 입찰 재개' : '신규 입찰 일시 중지'}
          </button>
        </div>
      </section>
    </div>
  );
}
