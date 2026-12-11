import Foundation

extension GitHubClient {
    func filterCatalog(_ field: SearchFilterField, organization: String, after: String?, token: String) async throws -> FilterCatalogPage {
        let selection: String
        var variables = ["after": after]
        switch field {
        case .organization:
            selection = "query($after:String){ owner:viewer { entries:organizations(first:100,after:$after)"
        case .repositories, .authors:
            variables["org"] = organization
            let connection = field == .repositories ? "repositories" : "membersWithRole"
            selection = "query($after:String,$org:String!){ owner:organization(login:$org) { entries:\(connection)(first:100,after:$after)"
        default:
            throw GitHubError.badResponse
        }
        let property = field == .repositories ? "name" : "login"
        let query = selection + " { nodes { value:\(property) } pageInfo { hasNextPage endCursor } } } }"
        let (data, response) = try await session.data(for: request(token: token, query: query, variables: variables))
        try validate(response)
        let body = try JSONDecoder().decode(CatalogResponse.self, from: data)
        guard body.errors == nil, let entries = body.data?.owner?.entries else { throw GitHubError.badResponse }
        let cursor = entries.pageInfo.endCursor
        guard !entries.pageInfo.hasNextPage || (cursor != nil && cursor != after) else { throw GitHubError.badResponse }
        return FilterCatalogPage(names: entries.nodes.compactMap { $0?.value }, nextCursor: entries.pageInfo.hasNextPage ? cursor : nil)
    }
}

private struct CatalogResponse: Decodable {
    struct Payload: Decodable {
        struct Owner: Decodable {
            struct Entries: Decodable {
                struct Node: Decodable { let value: String }
                let nodes: [Node?]
                let pageInfo: GitHubResponse.PageInfo
            }
            let entries: Entries
        }
        let owner: Owner?
    }
    struct Failure: Decodable {}
    let errors: [Failure]?
    let data: Payload?
}
