import Byte
import Cardinal
import IETF_RFC_1950
import IETF_RFC_1951
import IETF_RFC_1952

protocol StreamDecompressor {

    associatedtype Failure: Swift.Error

    var status: IETF.RFC.`1951`.Decompressor.Status { get }

    mutating func update<Input, Output>(
        _ input: Input,
        into output: inout Output,
        maximum: Cardinal
    ) throws(Failure) -> Input.Index
    where
        Input: Swift.Collection,
        Input.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte
}

extension IETF.RFC.`1950`.Decompressor: StreamDecompressor {
    typealias Failure = IETF.RFC.`1950`.Error
}

extension IETF.RFC.`1952`.Decompressor: StreamDecompressor {
    typealias Failure = IETF.RFC.`1952`.Error
}
