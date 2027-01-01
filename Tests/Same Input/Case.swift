struct Case {
    var request: Request
    var upload: Upload
    var target: Target
    var reload: Reload
    var reading: Reading
    let writing: Writing

    init(_ random: inout Random) {
        request = Request(&random)
        upload = Upload(&random)
        target = Target(&random)
        reload = Reload(&random)
        reading = Reading(&random)
        writing = Writing(&random)
    }

    var text: String {
        "request \(request.text); upload \(upload.text); target \(target.text); reload \(reload.text); "
            + "reading \(reading.text); writing \(writing.text)"
    }
}
