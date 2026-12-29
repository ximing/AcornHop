import type { ReactNode } from 'react';

interface AuthLayoutProps {
  title: string;
  children: ReactNode;
}

export default function AuthLayout({ title, children }: AuthLayoutProps) {
  return (
    <main className="flex min-h-dvh items-center justify-center bg-[var(--bg-primary)] px-5 py-8 sm:px-10">
      <div className="grid w-full max-w-[920px] items-center justify-items-center gap-6 md:grid-cols-2 md:gap-12">
        <div className="flex w-full flex-col items-center text-center">
          <div className="relative isolate w-full">
            <svg
              aria-hidden="true"
              className="absolute inset-0 -z-10 hidden h-full w-full text-[var(--accent)] md:block"
              viewBox="0 0 420 280"
              fill="none"
            >
              <path
                d="M10 207Q55 250 75 214C97 173 28 183 62 226C126 307 290 140 386 81"
                stroke="currentColor"
                strokeWidth="2"
                strokeLinecap="round"
                strokeDasharray="5 9"
                opacity=".4"
              />
              <path
                d="M363 48c11 0 19-7 20-19-1 12 6 19 17 19-11 1-17 7-18 19-1-12-8-18-19-19Z"
                fill="var(--brand-warm)"
                opacity=".8"
              />
              <circle cx="72" cy="106" r="5" fill="currentColor" opacity=".55" />
              <circle cx="348" cy="209" r="3" fill="currentColor" opacity=".4" />
            </svg>
            <img
              src="/mascot-hop.webp"
              alt=""
              className="mx-auto h-24 w-full object-contain md:h-auto md:max-w-[72%]"
            />
          </div>
          <h1 className="mt-2 flex items-baseline gap-3 text-[28px] font-bold text-[var(--text-primary)] md:text-[38px]">
            搬栗鼠
            <span
              lang="en"
              className="text-[19px] tracking-tight text-[var(--brand-warm)] md:text-[25px]"
            >
              AcornHop
            </span>
          </h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)] md:mt-2 md:text-base">
            传文件，发文字，随手记笔记
          </p>
        </div>
        <section className="w-full max-w-[410px] sm:rounded-[26px] sm:border sm:border-[var(--border-subtle)] sm:bg-[var(--bg-surface)] sm:p-9 sm:shadow-[0_16px_44px_-26px_rgba(14,73,60,0.2)]">
          <h2 className="mb-5 text-[22px] font-semibold text-[var(--text-primary)] max-sm:sr-only">
            {title}
          </h2>
          {children}
        </section>
      </div>
    </main>
  );
}
