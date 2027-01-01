// The equal input of rule-codes-forks F18: `rule codes fork input` builds this program over
// apple/swift-nio-extras and over this fork, and compares what comes out of both.

Same(
    make: { random in Case(&random) },
    show: { input in input.text },
    causes: Case.causes,
    operations: [
        ("convert an HTTP/1 request", { input in try input.request.convert() })
    ]
).run()
