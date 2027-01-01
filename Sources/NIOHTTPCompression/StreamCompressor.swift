import Byte
import IETF_RFC_1950
import IETF_RFC_1952

protocol StreamCompressor {

    mutating func update<Input, Output>(_ input: Input, into output: inout Output)
    where
        Input: Swift.Collection,
        Input.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte

    mutating func flush<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte

    consuming func finish<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte
}

extension IETF.RFC.`1950`.Compressor: StreamCompressor {}
extension IETF.RFC.`1952`.Compressor: StreamCompressor {}
