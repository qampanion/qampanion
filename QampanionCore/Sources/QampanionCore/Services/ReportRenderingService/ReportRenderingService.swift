//
//  ReportRenderingService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

protocol ReportRenderingServicing: Sendable {
    func imagePaths(of result: OutputTestResult) -> [String]
    func slidePaths(of result: OutputTestResult) -> [String]
    func planSlidePath(for item: OutputTestPlanResult.CaseInfo, result: OutputTestResult) -> String?
    func renderHTML(_ result: OutputTestResult, images: [String: Data]) -> String
    func renderMarkdown(_ result: OutputTestResult) -> String
    func renderPlanHTML(
        _ plan: OutputTestPlanResult,
        results: [TestCase.ID: OutputTestResult],
        slideImages: [TestCase.ID: Data],
    ) -> String
    func renderPlanMarkdown(_ plan: OutputTestPlanResult, results: [TestCase.ID: OutputTestResult]) -> String
}

struct ReportRenderingService: ReportRenderingServicing {
    func imagePaths(of result: OutputTestResult) -> [String] {
        numbered(result.steps).flatMap { item in
            [item.step.expectedPath, item.step.actualPath, item.step.diffPath].compactMap { $0 }
        }
    }

    func slidePaths(of result: OutputTestResult) -> [String] {
        numbered(result.steps).compactMap(\.step.actualPath)
    }

    func planSlidePath(for item: OutputTestPlanResult.CaseInfo, result: OutputTestResult) -> String? {
        let steps: [OutputTestResult.StepInfo] = numbered(result.steps).map(\.step)
        let failedStep: OutputTestResult.StepInfo? =
            item.status == .failed
                ? steps.first { $0.status == .failed && $0.actualPath != nil }
                : nil
        let step: OutputTestResult.StepInfo? = failedStep ?? steps.last { $0.actualPath != nil }
        return step?.actualPath
    }

    func renderHTML(_ result: OutputTestResult, images: [String: Data]) -> String {
        let steps: [NumberedStep] = numbered(result.steps)
        let slides: [Slide] = steps.compactMap { item in
            guard let path = item.step.actualPath, images[path] != nil else { return nil }
            return Slide(
                imageAttributes: "data-from=\"actual-\(item.number)\"",
                name: item.step.name,
                caption: "\(item.number). \(item.step.name)",
                link: nil,
            )
        }
        let counts: StatusCounts = StatusCounts(steps)
        let sections: [String] = [
            htmlHeader(title: result.testCaseName, status: result.status, details: details(of: result)),
            htmlSummary([(.passed, counts.passed), (.failed, counts.failed), (.skipped, counts.skipped)]),
            htmlPreview(slides),
            htmlBlocks(result.steps, images: images),
            htmlSelfHealing(result.selfHealingEvents),
        ]

        return htmlPage(
            title: result.testCaseName, sections: sections, hasSlides: !slides.isEmpty, hasImages: !images.isEmpty,
        )
    }

    func renderMarkdown(_ result: OutputTestResult) -> String {
        let steps: [NumberedStep] = numbered(result.steps)
        let counts: StatusCounts = StatusCounts(steps)
        var lines: [String] = ["# \(escapeMarkdown(result.testCaseName))", ""]

        let details: [(label: String, value: String)] =
            [("Status", result.status.title)]
                + details(of: result)
                + [("Steps", "\(counts.passed) passed, \(counts.failed) failed, \(counts.skipped) skipped")]
        lines += markdownList(details)

        lines += ["", "## Steps", "", "| # | Step | Status | Duration | Reason |", "| --- | --- | --- | --- | --- |"]
        lines += steps.map { item in
            let name: String = String(repeating: "↳ ", count: item.depth) + escapeMarkdown(item.step.name)
            let reason: String = escapeMarkdown(reasonText(of: item.step) ?? "")
            return
                "| \(item.number) | \(name) | \(item.step.status.title) | \(formatDuration(item.step.duration)) | \(reason) |"
        }

        return lines.joined(separator: "\n") + "\n"
    }

    func renderPlanHTML(
        _ plan: OutputTestPlanResult,
        results: [TestCase.ID: OutputTestResult],
        slideImages: [TestCase.ID: Data],
    ) -> String {
        let slides: [Slide] = plan.cases.enumerated().compactMap { index, item in
            slideImages[item.testCaseID].map {
                Slide(
                    imageAttributes: "src=\"\(dataURI($0))\"",
                    name: item.name,
                    caption: "\(index + 1). \(item.name)",
                    link: "\(reportDirectory(of: item))/\(ReportFileName.html)",
                )
            }
        }
        let counts: StatusCounts = StatusCounts(statuses: plan.cases.map(\.status))
        let sections: [String] = [
            htmlHeader(title: plan.testPlanName, status: plan.status, details: details(of: plan)),
            htmlSummary([(.passed, counts.passed), (.failed, counts.failed)]),
            htmlPreview(slides),
            htmlCases(plan, results: results),
        ]

        return htmlPage(title: plan.testPlanName, sections: sections, hasSlides: !slides.isEmpty, hasImages: false)
    }

    func renderPlanMarkdown(_ plan: OutputTestPlanResult, results: [TestCase.ID: OutputTestResult]) -> String {
        let counts: StatusCounts = StatusCounts(statuses: plan.cases.map(\.status))
        var lines: [String] = ["# \(escapeMarkdown(plan.testPlanName))", ""]

        let details: [(label: String, value: String)] =
            [("Status", plan.status.title)]
                + details(of: plan)
                + [("Test cases", "\(counts.passed) passed, \(counts.failed) failed")]
        lines += markdownList(details)

        lines += [
            "", "## Test cases", "", "| # | Test case | Status | Duration | Report |",
            "| --- | --- | --- | --- | --- |",
        ]
        lines += plan.cases.enumerated().map { index, item in
            let link: String =
                results[item.testCaseID] == nil
                    ? "" : "[Open report](\(encodePath(reportDirectory(of: item)))/\(ReportFileName.markdown))"
            return
                "| \(index + 1) | \(escapeMarkdown(item.name)) | \(item.status.title) | \(formatDuration(item.duration)) | \(link) |"
        }

        return lines.joined(separator: "\n") + "\n"
    }
}

// MARK: - Private Methods

private extension ReportRenderingService {
    func htmlPage(title: String, sections: [String], hasSlides: Bool, hasImages: Bool) -> String {
        let scripts: [String] = [hasSlides ? Self.slideshowScript : nil, hasImages ? Self.lightboxScript : nil]
            .compactMap { $0 }

        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(escapeHTML(title)) - Qampanion test report</title>
        <style>
        \(ReportStyles.css)
        </style>
        </head>
        <body>
        <main class="page">
        <div class="topbar">Qampanion</div>
        \(sections.filter { !$0.isEmpty }.joined(separator: "\n"))
        <footer class="footer">Generated by Qampanion</footer>
        </main>
        \(hasImages ? Self.lightbox : "")
        \(scripts.isEmpty ? "" : "<script>\n\(scripts.joined(separator: "\n"))\n</script>")
        </body>
        </html>

        """
    }

    func htmlHeader(title: String, status: OutputTestResult.Status, details: [(label: String, value: String)]) -> String
    {
        let items: String = details.map {
            "<div><dt>\(escapeHTML($0.label))</dt><dd>\(escapeHTML($0.value))</dd></div>"
        }.joined(separator: "\n")

        return """
        <header class="report-header">
        <div class="title-row">
        <h1>\(escapeHTML(title))</h1>
        <span class="\(status.badgeClass)">\(status.title)</span>
        </div>
        <dl class="details">
        \(items)
        </dl>
        </header>
        """
    }

    func htmlPreview(_ slides: [Slide]) -> String {
        guard !slides.isEmpty else { return "" }

        let figures: String = slides.enumerated().map { index, slide in
            let image: String = "<img \(slide.imageAttributes) alt=\"\(escapeHTML(slide.name))\">"
            let content: String = slide.link.map { "<a href=\"\(escapeHTML(encodePath($0)))\">\(image)</a>" } ?? image
            return """
            <figure data-slide\(index == 0 ? "" : " class=\"hidden\"")>
            \(content)
            <figcaption>\(escapeHTML(slide.caption))</figcaption>
            </figure>
            """
        }.joined(separator: "\n")

        return """
        <section class="card preview" aria-label="Preview">
        \(figures)
        <div class="controls\(slides.count > 1 ? "" : " hidden")">
        <button type="button" id="slide-prev" class="btn">Previous</button>
        <button type="button" id="slide-toggle" class="btn btn-primary">Start</button>
        <button type="button" id="slide-next" class="btn">Next</button>
        <span id="slide-counter"></span>
        </div>
        </section>
        """
    }

    func htmlSummary(_ counts: [(status: OutputTestResult.Status, count: Int)]) -> String {
        let badges: String = counts.map {
            "<span class=\"\($0.status.badgeClass)\">\($0.count) \($0.status.title.lowercased())</span>"
        }.joined(separator: "\n")

        return """
        <section class="summary" aria-label="Summary">
        \(badges)
        </section>
        """
    }

    func htmlCases(_ plan: OutputTestPlanResult, results: [TestCase.ID: OutputTestResult]) -> String {
        let rows: String = plan.cases.enumerated().map { index, item in
            let link: String =
                results[item.testCaseID] == nil
                    ? ""
                    : """
                    <a href="\(escapeHTML(encodePath(reportDirectory(of: item))))/\(ReportFileName.html)" class="btn">Open report</a>
                    """
            return """
            <li class="card case">
            <span class="step-num">\(index + 1)</span>
            <span class="case-name">\(escapeHTML(item.name))</span>
            <span class="\(item.status.badgeClass)">\(item.status.title)</span>
            <span class="step-time">\(formatDuration(item.duration))</span>
            \(link)
            </li>
            """
        }.joined(separator: "\n")

        return """
        <section>
        <h2>Test cases</h2>
        <ol class="cases">
        \(rows)
        </ol>
        </section>
        """
    }

    func htmlBlocks(_ steps: [OutputTestResult.StepInfo], images: [String: Data]) -> String {
        let items: [NumberedStep] = level(steps)
        var blocks: [String] = []
        var index: Int = items.startIndex

        while index < items.endIndex {
            let item: NumberedStep = items[index]
            if item.step.kind == .linkedSteps {
                blocks.append(
                    htmlBlock(
                        id: "step-\(item.number)",
                        number: item.number,
                        title: item.step.name,
                        status: item.step.status,
                        duration: item.step.duration,
                        rows: level(item.step.children, prefix: "\(item.number).", depth: 1),
                        images: images,
                    )
                )
                index += 1
            } else {
                let end: Int = items[index...].firstIndex { $0.step.kind == .linkedSteps } ?? items.endIndex
                let rows: [NumberedStep] = Array(items[index..<end])
                blocks.append(
                    htmlBlock(
                        id: "step-\(item.number)",
                        number: nil,
                        title: "Steps",
                        status: nil,
                        duration: rows.reduce(0) { $0 + $1.step.duration },
                        rows: rows,
                        images: images,
                    )
                )
                index = end
            }
        }

        return "<section class=\"blocks\" aria-label=\"Steps\">\n\(blocks.joined(separator: "\n"))\n</section>"
    }

    func htmlBlock(
        id: String,
        number: String?,
        title: String,
        status: OutputTestResult.Status?,
        duration: TimeInterval,
        rows: [NumberedStep],
        images: [String: Data],
    ) -> String {
        let leaves: [NumberedStep] = numbered(rows.map(\.step)).filter { $0.step.children.isEmpty }
        let failed: Int = leaves.filter { $0.step.status == .failed }.count
        let count: String = leaves.count == 1 ? "1 step" : "\(leaves.count) steps"
        let meta: String = failed == 0 ? count : "\(count), \(failed) failed"
        let isFailed: Bool = failed > 0 || status == .failed

        return """
        <section id="\(id)" class="block\(isFailed ? " block-failed" : "")">
        <header class="block-head">
        \(number.map { "<span class=\"step-num\">\($0)</span>" } ?? "")
        <h2 class="block-title">\(escapeHTML(title))</h2>
        \(status.map { "<span class=\"\($0.badgeClass)\">\($0.title)</span>" } ?? "")
        <span class="block-meta">\(meta)</span>
        <span class="step-time">\(formatDuration(duration))</span>
        </header>
        \(rows.isEmpty ? "" : "<div class=\"block-body\">\n\(htmlStepList(rows, images: images))\n</div>")
        </section>
        """
    }

    func htmlStepList(_ rows: [NumberedStep], images: [String: Data]) -> String {
        let items: String = rows.map { htmlStep($0, images: images) }.joined(separator: "\n")

        return "<ol class=\"steps\">\n\(items)\n</ol>"
    }

    func htmlStep(_ item: NumberedStep, images: [String: Data]) -> String {
        let step: OutputTestResult.StepInfo = item.step
        let kind: String = step.kind == .default ? "" : "<span class=\"step-kind\">\(step.kind.title)</span>"
        let reason: String = reasonText(of: step).map { "<p class=\"step-reason\">\(escapeHTML($0))</p>" } ?? ""
        let figures: String = stepImages(of: step, from: images).map {
            """
            <figure class="shot">
            <img id="\($0.title.lowercased())-\(item.number)" src="\(dataURI($0.data))" alt="\($0.title): \(escapeHTML(step.name))">
            <figcaption>\($0.title)</figcaption>
            </figure>
            """
        }.joined(separator: "\n")
        let snapshots: String = figures.isEmpty ? "" : "<div class=\"shots\">\n\(figures)\n</div>"
        let children: String =
            step.children.isEmpty
                ? ""
                : """
                <div class="group">
                \(htmlStepList(level(step.children, prefix: "\(item.number).", depth: item.depth + 1), images: images))
                </div>
                """

        return """
        <li id="step-\(item.number)" class="step\(step.status == .failed ? " step-failed" : "")">
        <div class="step-row">
        <span class="step-num">\(item.number)</span>
        <span class="step-name">\(escapeHTML(step.name))</span>
        \(kind)
        <span class="\(step.status.badgeClass)">\(step.status.title)</span>
        <span class="step-time">\(formatDuration(step.duration))</span>
        </div>
        \(reason)
        \(snapshots)
        \(children)
        </li>
        """
    }

    func htmlSelfHealing(_ events: [OutputTestResult.SelfHealingEvent]) -> String {
        guard !events.isEmpty else { return "" }

        let items: String = events.map {
            "<li><strong>\($0.kind.title):</strong> \(escapeHTML($0.text))</li>"
        }.joined(separator: "\n")

        return """
        <section>
        <h2>Self-healing</h2>
        <ul class="card healing">
        \(items)
        </ul>
        </section>
        """
    }

    func details(of result: OutputTestResult) -> [(label: String, value: String)] {
        details(startedAt: result.startedAt, finishedAt: result.finishedAt, device: result.device, app: result.app)
    }

    func details(of plan: OutputTestPlanResult) -> [(label: String, value: String)] {
        details(startedAt: plan.startedAt, finishedAt: plan.finishedAt, device: plan.device, app: plan.app)
    }

    func details(
        startedAt: Date,
        finishedAt: Date,
        device: OutputTestResult.DeviceInfo,
        app: OutputTestResult.AppInfo?,
    ) -> [(label: String, value: String)] {
        var details: [(label: String, value: String)] = [
            (
                "Started",
                startedAt.formatted(Date.FormatStyle(date: .long, time: .standard).locale(Locale(identifier: "en_US"))),
            ),
            ("Duration", formatDuration(finishedAt.timeIntervalSince(startedAt))),
            ("Device", "\(device.name) (\(device.operatingSystem.displayName))"),
        ]
        if let app {
            details.append(("App", "\(app.name) \(app.version)"))
        }
        return details
    }

    func reportDirectory(of item: OutputTestPlanResult.CaseInfo) -> String {
        "../\(item.testCaseID.uuidString)"
    }

    func markdownList(_ details: [(label: String, value: String)]) -> [String] {
        details.map { "- **\($0.label):** \(escapeMarkdown($0.value))" }
    }

    func numbered(_ steps: [OutputTestResult.StepInfo], prefix: String = "", depth: Int = 0) -> [NumberedStep] {
        level(steps, prefix: prefix, depth: depth).flatMap { item in
            [item] + numbered(item.step.children, prefix: "\(item.number).", depth: depth + 1)
        }
    }

    func level(_ steps: [OutputTestResult.StepInfo], prefix: String = "", depth: Int = 0) -> [NumberedStep] {
        steps.enumerated().map { index, step in
            NumberedStep(number: "\(prefix)\(index + 1)", depth: depth, step: step)
        }
    }

    func stepImages(of step: OutputTestResult.StepInfo, from images: [String: Data]) -> [(title: String, data: Data)] {
        [("Expected", step.expectedPath), ("Actual", step.actualPath), ("Diff", step.diffPath)].compactMap {
            title, path in
            path.flatMap { images[$0] }.map { (title, $0) }
        }
    }

    func dataURI(_ data: Data) -> String {
        "data:image/png;base64,\(data.base64EncodedString())"
    }

    func reasonText(of step: OutputTestResult.StepInfo) -> String? {
        let message: String? = step.failureErrorMessage.flatMap { $0.isEmpty ? nil : $0 }
        switch (step.failureReason, message) {
        case let (reason?, message?):
            return "\(reason.title): \(message)"
        case let (reason?, nil):
            return reason.title
        case let (nil, message?):
            return message
        case (nil, nil):
            return nil
        }
    }

    func formatDuration(_ duration: TimeInterval) -> String {
        guard duration >= 60 else {
            return String(format: "%.1f s", duration)
        }
        let seconds: Int = Int(duration.rounded())
        return "\(seconds / 60) min \(seconds % 60) s"
    }

    func encodePath(_ path: String) -> String {
        path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
    }

    func escapeHTML(_ text: String) -> String {
        text
            .replacing("&", with: "&amp;")
            .replacing("<", with: "&lt;")
            .replacing(">", with: "&gt;")
            .replacing("\"", with: "&quot;")
            .replacing("'", with: "&#39;")
    }

    func escapeMarkdown(_ text: String) -> String {
        var escaped: String = text.replacing(/\s*\n\s*/, with: " ")
        for character in ["\\", "|", "*", "_", "`", "<", "["] {
            escaped = escaped.replacing(character, with: "\\" + character)
        }
        return escaped
    }
}

// MARK: - Nested Types

private extension ReportRenderingService {
    static let lightbox: String = """
    <dialog id="lightbox" class="lightbox">
    <button type="button" class="btn btn-primary">Close</button>
    <img id="lightbox-image" alt="">
    </dialog>
    """

    static let slideshowScript: String = """
    (function () {
      var slides = document.querySelectorAll('[data-slide]');
      var counter = document.getElementById('slide-counter');
      var toggle = document.getElementById('slide-toggle');
      var index = 0;
      var timer = null;
      function show(next) {
        index = (next + slides.length) % slides.length;
        slides.forEach(function (slide, i) { slide.classList.toggle('hidden', i !== index); });
        var image = slides[index].querySelector('img');
        if (!image.getAttribute('src')) { image.src = document.getElementById(image.dataset.from).src; }
        counter.textContent = (index + 1) + ' / ' + slides.length;
      }
      function play() {
        timer = setInterval(function () { show(index + 1); }, 1250);
        toggle.textContent = 'Pause';
      }
      function pause() {
        clearInterval(timer);
        timer = null;
        toggle.textContent = 'Start';
      }
      document.getElementById('slide-prev').addEventListener('click', function () { show(index - 1); });
      document.getElementById('slide-next').addEventListener('click', function () { show(index + 1); });
      toggle.addEventListener('click', function () { if (timer === null) { play(); } else { pause(); } });
      show(0);
    })();
    """

    static let lightboxScript: String = """
    (function () {
      var dialog = document.getElementById('lightbox');
      var zoomed = document.getElementById('lightbox-image');
      document.addEventListener('click', function (event) {
        var image = event.target.closest('.shot img');
        if (image === null) { return; }
        zoomed.src = image.src;
        zoomed.alt = image.alt;
        dialog.showModal();
      });
      dialog.addEventListener('click', function () { dialog.close(); });
    })();
    """

    struct NumberedStep {
        let number: String
        let depth: Int
        let step: OutputTestResult.StepInfo
    }

    struct Slide {
        let imageAttributes: String
        let name: String
        let caption: String
        let link: String?
    }

    struct StatusCounts {
        // MARK: Properties

        let passed: Int
        let failed: Int
        let skipped: Int

        // MARK: Lifecycle

        init(_ steps: [NumberedStep]) {
            self.init(statuses: steps.filter { $0.step.children.isEmpty }.map(\.step.status))
        }

        init(statuses: [OutputTestResult.Status]) {
            passed = statuses.filter { $0 == .passed }.count
            failed = statuses.filter { $0 == .failed }.count
            skipped = statuses.filter { $0 == .skipped }.count
        }
    }
}

private extension OutputTestResult.Status {
    var title: String {
        switch self {
        case .passed: "Passed"
        case .failed: "Failed"
        case .skipped: "Skipped"
        case .cancelled: "Cancelled"
        }
    }

    var badgeClass: String {
        "badge badge-\(rawValue)"
    }
}

private extension OutputTestResult.StepInfo.Kind {
    var title: String {
        switch self {
        case .default: "Step"
        case .linkedSteps: "Linked steps"
        case .networkRequest: "Network request"
        case .script: "Script"
        }
    }
}

private extension OutputTestResult.FailureReason {
    var title: String {
        switch self {
        case .internalError: "Internal error"
        case .snapshotMismatch: "Snapshot mismatch"
        case .actionExecutionFailed: "Action failed"
        case .networkRequestStatusMismatch: "Network status mismatch"
        case .networkRequestResponseMismatch: "Network response mismatch"
        case .scriptExecutionFailed: "Script failed"
        }
    }
}

private extension OutputTestResult.SelfHealingEvent.Kind {
    var title: String {
        switch self {
        case .stepSent: "Step sent"
        case .verdict: "Verdict"
        case .fixesApplied: "Fixes applied"
        case .stepSkipped: "Step skipped"
        case .terminated: "Terminated"
        case .failed: "Failed"
        case .limitReached: "Limit reached"
        }
    }
}
