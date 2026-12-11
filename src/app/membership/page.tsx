import { redirect } from 'next/navigation';

// 길드 가입 신청 페이지는 없어졌습니다 (길드 소속 = 디스코드 역할). 예전 주소는 메인으로 보냅니다.
export default function MembershipPage() {
  redirect('/');
}
