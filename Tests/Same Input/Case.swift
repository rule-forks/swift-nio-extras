struct Case {
    var request: Request

    init(_ random: inout Random) {
        request = Request(&random)
    }

    var text: String { request.text }
}
