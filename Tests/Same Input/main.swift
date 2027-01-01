// The equal input of rule-codes-forks F18: `rule codes fork input` builds this program over
// apple/swift-nio-extras and over this fork, and compares what comes out of both.

Same(
    make: { random in Case(&random) },
    show: { input in input.text },
    causes: Case.causes,
    operations: [
        ("convert an HTTP/1 request", { input in try input.request.convert() }),
        ("begin an upload", { input in try input.upload.begin() }),
        ("resume an upload", { input in try input.upload.resume() }),
        ("ask for a responsiveness path", { input in try input.target.ask() }),
        ("reload certificates at an interval", { input in try input.reload.run() }),
        ("read a compressed request", { input in try input.reading.requests() }),
        ("read a compressed response", { input in try input.reading.responses() }),
        ("compress a request", { input in try input.writing.requests() }),
        ("compress a response", { input in try input.writing.responses() }),
    ]
).run()
