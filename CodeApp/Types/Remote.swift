//
//  RemoteType.swift
//  Code
//
//  Created by Ken Chung on 10/11/2022.
//

import Foundation

enum RemoteType: String, CaseIterable, Identifiable {
    case sftp
    case ftp
    case ftps
    var id: String { self.rawValue }
}

enum RemoteWorkspacePath: String, CaseIterable {
    case serverDefault
    case home
    case lastOpened

    static var defaultValue: Self {
        UserDefaults.standard.bool(forKey: "remoteShouldResolveHomePath") ? .home : .serverDefault
    }
}

struct RemoteHost: Codable {
    var url: String
    var useKeyAuth: Bool  // Legacy flag for in-file id_rsa key authentication (.ssh/id_rsa)
    var displayName: String?
    var privateKeyContentKeychainID: String?
    var privateKeyPath: String?
    /// `id` of the jump host
    var jumpServerUrl: String?
    /// Not set for hosts saved before 1.12.5
    var username: String?
    var lastWorkspacePath: String?

    /// Several accounts on the same server are separate hosts
    var id: String {
        username.map { "\($0)@\(url)" } ?? url
    }

    var rowDisplayName: String {
        if let displayName {
            return displayName
        }
        let host = URL(string: self.url)?.host ?? ""
        return username.map { "\($0)@\(host)" } ?? host
    }
}

enum RemoteAuthenticationMode {
    case plainUsernamePassword(URLCredential)
    // File path of the ssh keys, default to Documents/.ssh
    case inFileSSHKey(URLCredential, URL?)
    case inMemorySSHKey(URLCredential, String)

    var credentials: URLCredential {
        switch self {
        case .inFileSSHKey(let credentials, _), .inMemorySSHKey(let credentials, _),
            .plainUsernamePassword(let credentials):
            return credentials
        }
    }
}
