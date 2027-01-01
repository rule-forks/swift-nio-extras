struct Case {
    var request: Request
    var upload: Upload
    var target: Target
    var reload: Reload

    init(_ random: inout Random) {
        request = Request(&random)
        upload = Upload(&random)
        target = Target(&random)
        reload = Reload(&random)
    }

    var text: String {
        "request \(request.text); upload \(upload.text); target \(target.text); reload \(reload.text)"
    }
}
