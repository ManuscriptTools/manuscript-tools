import Foundation
import PropositionsKit

// What the command does is in PropositionsKit (PropositionsCLI); this file prints and exits.
func show(_ result: CommandResult) {
    for (index, line) in result.stdout.enumerated() {
        print(line, terminator: result.endsOpen && index == result.stdout.count - 1 ? "" : "\n")
    }
    fflush(stdout)
    result.stderr.forEach { FileHandle.standardError.write(Data(($0 + "\n").utf8)) }
}

let result = PropositionsCLI.run(
    Array(CommandLine.arguments.dropFirst()),
    workingDirectory: URL(fileURLWithPath: FileManager.default.currentDirectoryPath), first: show)
show(result)
exit(result.exitCode)
