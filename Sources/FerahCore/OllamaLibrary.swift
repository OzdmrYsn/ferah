import Foundation

/// Ollama'nın model klasöründeki (~/.ollama/models) modellerin adlarını okur.
public enum OllamaLibrary {
    /// "qwen3.5:9b", "nomic-embed-text" gibi adlar; varsayılan "library" ad alanı
    /// ve "latest" etiketi gösterilmez.
    public static func modelNames(in modelsFolder: URL) -> [String] {
        let registries = modelsFolder.appendingPathComponent("manifests", isDirectory: true)
        let fm = FileManager.default
        var names: [String] = []
        for registry in children(of: registries) {
            for namespace in children(of: registry) {
                for model in children(of: namespace) {
                    let tags = ((try? fm.contentsOfDirectory(atPath: model.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
                    for tag in tags {
                        var name = model.lastPathComponent
                        if namespace.lastPathComponent != "library" {
                            name = namespace.lastPathComponent + "/" + name
                        }
                        if registry.lastPathComponent != "registry.ollama.ai" {
                            name = registry.lastPathComponent + "/" + name
                        }
                        if tag != "latest" { name += ":" + tag }
                        names.append(name)
                    }
                }
            }
        }
        return names.sorted()
    }

    private static func children(of url: URL) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        return items.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
