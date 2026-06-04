//
//  BuddyWAVFileBuilderTests.swift
//  leanring-buddyTests
//
//  Tests for BuddyWAVFileBuilder's WAV header construction.
//  Validates the RIFF/WAVE container format, fmt sub-chunk fields,
//  and data sub-chunk against the WAV specification.
//

import Foundation
import Testing
@testable import leanring_buddy

struct BuddyWAVFileBuilderTests {

    // MARK: - Header Structure

    @Test func wavDataStartsWithRIFFHeader() {
        let pcmData = Data(repeating: 0, count: 100)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // Bytes 0-3: "RIFF"
        let riffChunkID = String(data: wavData[0..<4], encoding: .ascii)
        #expect(riffChunkID == "RIFF")
    }

    @Test func wavDataContainsWAVEFormat() {
        let pcmData = Data(repeating: 0, count: 100)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // Bytes 8-11: "WAVE"
        let waveFormat = String(data: wavData[8..<12], encoding: .ascii)
        #expect(waveFormat == "WAVE")
    }

    @Test func wavDataContainsFmtSubChunk() {
        let pcmData = Data(repeating: 0, count: 100)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // Bytes 12-15: "fmt "
        let fmtChunkID = String(data: wavData[12..<16], encoding: .ascii)
        #expect(fmtChunkID == "fmt ")
    }

    @Test func wavDataContainsDataSubChunk() {
        let pcmData = Data(repeating: 0, count: 100)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // Bytes 36-39: "data"
        let dataChunkID = String(data: wavData[36..<40], encoding: .ascii)
        #expect(dataChunkID == "data")
    }

    // MARK: - File Size Fields

    @Test func riffChunkSizeMatchesPCMPayloadPlusHeaderOverhead() {
        let pcmData = Data(repeating: 0xAB, count: 200)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 44100
        )

        // Bytes 4-7: file size minus 8 (RIFF header)
        // Should be 36 (header overhead) + pcmData.count
        let riffChunkSize = wavData[4..<8].withUnsafeBytes { $0.load(as: UInt32.self) }
        let expectedRiffChunkSize = UInt32(36 + pcmData.count)
        #expect(riffChunkSize == expectedRiffChunkSize)
    }

    @Test func dataChunkSizeMatchesPCMPayloadLength() {
        let pcmData = Data(repeating: 0xCD, count: 500)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // Bytes 40-43: data chunk size
        let dataChunkSize = wavData[40..<44].withUnsafeBytes { $0.load(as: UInt32.self) }
        #expect(dataChunkSize == UInt32(pcmData.count))
    }

    // MARK: - Format Fields

    @Test func audioFormatIsPCM() {
        let pcmData = Data(repeating: 0, count: 50)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // Bytes 20-21: audio format (1 = PCM)
        let audioFormat = wavData[20..<22].withUnsafeBytes { $0.load(as: UInt16.self) }
        #expect(audioFormat == 1)
    }

    @Test func channelCountIsStoredCorrectly() {
        let pcmData = Data(repeating: 0, count: 50)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000,
            channelCount: 1
        )

        // Bytes 22-23: number of channels
        let numberOfChannels = wavData[22..<24].withUnsafeBytes { $0.load(as: UInt16.self) }
        #expect(numberOfChannels == 1)
    }

    @Test func sampleRateIsStoredCorrectly() {
        let pcmData = Data(repeating: 0, count: 50)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 44100
        )

        // Bytes 24-27: sample rate
        let storedSampleRate = wavData[24..<28].withUnsafeBytes { $0.load(as: UInt32.self) }
        #expect(storedSampleRate == 44100)
    }

    @Test func byteRateIsCalculatedCorrectly() {
        let sampleRate = 16000
        let channelCount = 1
        let bitsPerSample = 16
        let expectedByteRate = sampleRate * channelCount * bitsPerSample / 8

        let pcmData = Data(repeating: 0, count: 50)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: sampleRate,
            channelCount: channelCount,
            bitsPerSample: bitsPerSample
        )

        // Bytes 28-31: byte rate
        let storedByteRate = wavData[28..<32].withUnsafeBytes { $0.load(as: UInt32.self) }
        #expect(storedByteRate == UInt32(expectedByteRate))
    }

    @Test func blockAlignIsCalculatedCorrectly() {
        let channelCount = 1
        let bitsPerSample = 16
        let expectedBlockAlign = channelCount * bitsPerSample / 8

        let pcmData = Data(repeating: 0, count: 50)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000,
            channelCount: channelCount,
            bitsPerSample: bitsPerSample
        )

        // Bytes 32-33: block align
        let storedBlockAlign = wavData[32..<34].withUnsafeBytes { $0.load(as: UInt16.self) }
        #expect(storedBlockAlign == UInt16(expectedBlockAlign))
    }

    @Test func bitsPerSampleIsStoredCorrectly() {
        let pcmData = Data(repeating: 0, count: 50)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000,
            bitsPerSample: 16
        )

        // Bytes 34-35: bits per sample
        let storedBitsPerSample = wavData[34..<36].withUnsafeBytes { $0.load(as: UInt16.self) }
        #expect(storedBitsPerSample == 16)
    }

    // MARK: - PCM Data Payload

    @Test func pcmAudioDataIsAppendedAfterHeader() {
        let pcmData = Data([0x01, 0x02, 0x03, 0x04, 0x05])
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // WAV header is 44 bytes; PCM data starts at byte 44
        let headerSize = 44
        let extractedPCMData = wavData[headerSize..<headerSize + pcmData.count]
        #expect(Data(extractedPCMData) == pcmData)
    }

    @Test func totalWAVFileSizeIsHeaderPlusPCMData() {
        let pcmData = Data(repeating: 0xFF, count: 1000)
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        // 44-byte header + PCM data
        #expect(wavData.count == 44 + pcmData.count)
    }

    @Test func emptyPCMDataProducesValidHeaderOnlyWAV() {
        let pcmData = Data()
        let wavData = BuddyWAVFileBuilder.buildWAVData(
            fromPCM16MonoAudio: pcmData,
            sampleRate: 16000
        )

        #expect(wavData.count == 44)

        let dataChunkSize = wavData[40..<44].withUnsafeBytes { $0.load(as: UInt32.self) }
        #expect(dataChunkSize == 0)
    }
}
