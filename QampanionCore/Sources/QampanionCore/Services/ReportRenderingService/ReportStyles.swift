//
//  ReportStyles.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

enum ReportStyles {
    static let css: String = #"""
    :root {
      --ink: rgb(33 33 35);
      --ink-deep: rgb(10 42 140);
      --brand: rgb(0 100 254);
      --badge: rgb(225 238 255);
      --surface-dark: rgb(30 30 30);
      --qn-50: #f8fafc;
      --qn-100: #f1f5f9;
      --qn-200: #e2e8f0;
      --qn-300: #cbd5e1;
      --qn-500: #64748b;
      --qn-700: #334155;
      --qn-900: #0f172a;
      --radius-sm: 0.5rem;
      --radius-md: 0.75rem;
      --radius-lg: 1.2rem;
    }

    * { box-sizing: border-box; }

    body {
      margin: 0;
      color: var(--ink);
      font-family: "Inter", ui-sans-serif, system-ui, sans-serif;
      line-height: 1.5;
      text-rendering: optimizeLegibility;
      -webkit-font-smoothing: antialiased;
      background-color: #fff;
      background-image:
        radial-gradient(ellipse 60% 55% at 15% 0%, rgb(122 184 255 / 0.1), transparent),
        radial-gradient(ellipse 70% 60% at 65% 0%, rgb(169 184 255 / 0.12), transparent),
        radial-gradient(ellipse 45% 45% at 100% 15%, rgb(205 175 255 / 0.08), transparent);
      background-size: 100% 36rem;
      background-repeat: no-repeat;
    }

    h1, h2 { margin: 0; letter-spacing: -0.02em; line-height: 1.2; overflow-wrap: anywhere; }
    h1 { font-size: clamp(1.75rem, 4vw, 2.5rem); font-weight: 700; }
    h2 { font-size: 1.25rem; font-weight: 700; }
    figure, ol, ul, p, dl { margin: 0; }
    ol, ul { padding: 0; list-style: none; }

    .page { display: grid; gap: 1.5rem; max-width: 72rem; margin: 0 auto; padding: 0.75rem 1rem 2rem; }
    .page > * { min-width: 0; }
    .topbar {
      padding: 0.75rem 1rem;
      border-radius: var(--radius-lg);
      background: var(--surface-dark);
      color: #fff;
      font-weight: 600;
    }
    .footer { color: var(--qn-500); font-size: 0.875rem; text-align: center; }

    .card { background: var(--qn-50); border: 1px solid var(--qn-200); border-radius: var(--radius-lg); }

    .title-row { display: flex; flex-wrap: wrap; align-items: center; gap: 0.75rem; }
    .details {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(9rem, 1fr));
      gap: 0.75rem;
      margin-top: 1rem;
    }
    .details div {
      padding: 0.75rem 1rem;
      background: var(--qn-50);
      border: 1px solid var(--qn-200);
      border-radius: var(--radius-md);
    }
    .details dt { color: var(--qn-500); font-size: 0.75rem; letter-spacing: 0.05em; text-transform: uppercase; }
    .details dd { margin: 0; font-weight: 600; overflow-wrap: anywhere; }

    .badge {
      display: inline-block;
      padding: 0.125rem 0.625rem;
      border-radius: 999px;
      font-size: 0.75rem;
      font-weight: 600;
      white-space: nowrap;
    }
    .report-header .badge, .summary .badge { padding: 0.25rem 0.75rem; font-size: 0.875rem; }
    .badge-passed { background: #bbf7d0; color: #166534; }
    .badge-failed { background: #fecaca; color: #991b1b; }
    .badge-skipped { background: var(--qn-200); color: var(--qn-700); }
    .badge-cancelled { background: #fde68a; color: #92400e; }
    .summary { display: flex; flex-wrap: wrap; gap: 0.5rem; }

    .btn {
      display: inline-block;
      padding: 0.5rem 1rem;
      border: 1px solid var(--qn-200);
      border-radius: var(--radius-md);
      background: var(--qn-100);
      color: var(--ink);
      font: inherit;
      font-size: 0.875rem;
      font-weight: 600;
      text-decoration: none;
      cursor: pointer;
      transition: background-color 0.15s;
    }
    .btn:hover { background: var(--qn-200); }
    .btn-primary { border-color: var(--qn-900); background: var(--qn-900); color: #fff; }
    .btn-primary:hover { background: var(--qn-700); }
    .btn:focus-visible { outline: 2px solid var(--brand); outline-offset: 2px; }

    .preview { padding: 1.25rem; text-align: center; }
    .preview img {
      max-width: 100%;
      max-height: 28rem;
      width: auto;
      border: 1px solid var(--qn-200);
      border-radius: var(--radius-md);
      background: #fff;
    }
    .preview figcaption { margin-top: 0.5rem; color: var(--qn-500); font-size: 0.875rem; }
    .controls {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: center;
      gap: 0.5rem;
      margin-top: 1rem;
    }
    #slide-counter { margin-left: 0.5rem; color: var(--qn-500); font-size: 0.875rem; }
    .hidden { display: none; }

    .blocks { display: grid; gap: 1rem; }
    .block { overflow: hidden; border: 1px solid var(--qn-200); border-radius: var(--radius-lg); background: #fff; }
    .block-failed { border-color: #fca5a5; }
    .block-head {
      display: flex;
      flex-wrap: wrap;
      align-items: baseline;
      gap: 0.5rem 0.75rem;
      padding: 0.875rem 1rem;
      background: var(--qn-50);
    }
    .block-title { flex: 1 1 0; min-width: 8rem; font-size: 1.0625rem; font-weight: 600; }
    .block-meta, .step-time { color: var(--qn-500); font-size: 0.875rem; }
    .block-body { padding: 0.25rem 0.5rem; border-top: 1px solid var(--qn-200); }

    .step { padding: 0.625rem 0.5rem; }
    .step + .step { border-top: 1px solid var(--qn-100); }
    .step-failed { border-radius: var(--radius-sm); background: #fef2f2; }
    .step-row { display: flex; flex-wrap: wrap; align-items: baseline; gap: 0.25rem 0.625rem; font-size: 0.9375rem; }
    .step-num { min-width: 1.75rem; color: var(--qn-500); font-size: 0.875rem; font-variant-numeric: tabular-nums; }
    .step-name { flex: 1 1 0; min-width: 8rem; overflow-wrap: anywhere; }
    .step-kind {
      padding: 0.125rem 0.5rem;
      border-radius: var(--radius-sm);
      background: var(--badge);
      color: var(--ink-deep);
      font-size: 0.75rem;
      font-weight: 600;
    }
    .step-reason {
      margin: 0.375rem 0 0 2.375rem;
      color: #991b1b;
      font-size: 0.875rem;
      overflow-wrap: anywhere;
      white-space: pre-wrap;
    }
    .group { margin: 0.5rem 0 0 0.875rem; padding-left: 0.75rem; border-left: 2px solid var(--qn-300); }

    .shots { display: flex; gap: 0.75rem; margin: 0.625rem 0 0 2.375rem; overflow-x: auto; }
    .shot { flex: 0 1 auto; min-width: 0; }
    .shot img {
      display: block;
      width: auto;
      max-width: 100%;
      max-height: 14rem;
      border: 1px solid var(--qn-200);
      border-radius: var(--radius-sm);
      background: #fff;
      cursor: zoom-in;
    }
    .shot figcaption { margin-top: 0.25rem; color: var(--qn-500); font-size: 0.75rem; text-align: center; }

    .lightbox { padding: 0; border: 0; background: transparent; overflow: visible; cursor: zoom-out; }
    .lightbox::backdrop { background: rgb(15 23 42 / 0.8); }
    .lightbox img { display: block; max-width: 95vw; max-height: 90vh; border-radius: var(--radius-md); }
    .lightbox .btn { position: fixed; top: 1rem; right: 1rem; }

    .cases { display: grid; gap: 0.5rem; margin-top: 0.75rem; }
    .case { display: flex; flex-wrap: wrap; align-items: center; gap: 0.5rem 0.75rem; padding: 0.75rem 1rem; }
    .case-name { flex: 1 1 12rem; font-weight: 600; overflow-wrap: anywhere; }
    .case .step-reason { flex: 1 1 100%; margin-top: 0; }
    .healing { margin-top: 0.75rem; padding: 1rem; font-size: 0.875rem; overflow-wrap: anywhere; }
    .healing li + li { margin-top: 0.5rem; }

    @media (max-width: 640px) {
      .page { padding: 0.5rem 0.5rem 1.5rem; }
      .block-head { padding: 0.75rem; }
      .step-reason, .shots { margin-left: 0; }
      .group { margin-left: 0.25rem; padding-left: 0.5rem; }
    }

    @media (prefers-reduced-motion: reduce) {
      .btn { transition: none; }
    }
    """#
}
