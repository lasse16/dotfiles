#!/usr/bin/env bash

# Look up HTTP status codes with fzf.
# Preview shows a short description, <enter> opens the MDN page for the code.
# Descriptions and link targets: https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Status
http-status() {
	local browser="${BROWSER:-xdg-open}"
	local mdn="https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Status"

	cat <<-'EOF' |
		100	Continue	Interim response indicating that the client should continue the request or ignore it if the request is already finished.
		101	Switching Protocols	Sent in response to an Upgrade request header; indicates the protocol the server is switching to.
		102	Processing	Deprecated WebDAV code: the request was received by the server, but no status was available at the time of the response.
		103	Early Hints	Intended to be used with the Link header, letting the user agent start preloading resources while the server prepares a response.
		200	OK	The request succeeded. The meaning of "success" depends on the HTTP method used.
		201	Created	The request succeeded and a new resource was created as a result. Typically sent after POST or some PUT requests.
		202	Accepted	The request has been received but not yet acted upon. Intended for cases where another process or server handles the request, or for batch processing.
		203	Non-Authoritative Information	The returned metadata is not exactly the same as available from the origin server, but collected from a local or third-party copy.
		204	No Content	There is no content to send for this request, but the headers are useful.
		205	Reset Content	Tells the user agent to reset the document which sent this request.
		206	Partial Content	Used in response to a range request when the client has requested a part or parts of a resource.
		207	Multi-Status	WebDAV: conveys information about multiple resources, for situations where multiple status codes might be appropriate.
		208	Already Reported	WebDAV: used inside a <dav:propstat> response element to avoid repeatedly enumerating internal members of multiple bindings to the same collection.
		226	IM Used	The server fulfilled a GET request, and the response is a representation of the result of one or more instance-manipulations applied to the current instance.
		300	Multiple Choices	The request has more than one possible response. The user agent or user should choose one of them.
		301	Moved Permanently	The URL of the requested resource has been changed permanently. The new URL is given in the response.
		302	Found	The URI of the requested resource has been changed temporarily. The same URI should be used by the client in future requests.
		303	See Other	Directs the client to get the requested resource at another URI with a GET request.
		304	Not Modified	Used for caching: the response has not been modified, so the client can continue to use the same cached version.
		305	Use Proxy	Deprecated: indicated that a requested response must be accessed by a proxy. Deprecated due to security concerns.
		306	unused	No longer used, but reserved. It was used in a previous version of the HTTP/1.1 specification.
		307	Temporary Redirect	Like 302, but the user agent must not change the HTTP method used in the redirected request.
		308	Permanent Redirect	Like 301, but the user agent must not change the HTTP method used in the redirected request.
		400	Bad Request	The server cannot or will not process the request due to a perceived client error (e.g. malformed request syntax).
		401	Unauthorized	The client must authenticate itself to get the requested response. Semantically this means "unauthenticated".
		402	Payment Required	Initial purpose was digital payment systems; rarely used and no standard convention exists.
		403	Forbidden	The client does not have access rights to the content. Unlike 401, the client's identity is known to the server.
		404	Not Found	The server cannot find the requested resource. May also be sent instead of 403 to hide a resource from an unauthorized client.
		405	Method Not Allowed	The request method is known by the server but is not supported by the target resource.
		406	Not Acceptable	After server-driven content negotiation, no content conforming to the criteria given by the user agent was found.
		407	Proxy Authentication Required	Similar to 401, but authentication needs to be done by a proxy.
		408	Request Timeout	Sent on an idle connection by some servers; the server would like to shut down this unused connection.
		409	Conflict	The request conflicts with the current state of the server.
		410	Gone	The requested content has been permanently deleted from the server, with no forwarding address.
		411	Length Required	The request was rejected because the Content-Length header field is not defined and the server requires it.
		412	Precondition Failed	The client indicated preconditions in its headers which the server does not meet.
		413	Content Too Large	The request body is larger than limits defined by the server.
		414	URI Too Long	The URI requested by the client is longer than the server is willing to interpret.
		415	Unsupported Media Type	The media format of the requested data is not supported by the server.
		416	Range Not Satisfiable	The ranges specified by the Range header field in the request cannot be fulfilled.
		417	Expectation Failed	The expectation indicated by the Expect request header field cannot be met by the server.
		418	I'm a teapot	The server refuses the attempt to brew coffee with a teapot.
		421	Misdirected Request	The request was directed at a server that is not able to produce a response for the scheme and authority in the request URI.
		422	Unprocessable Content	WebDAV: the request was well-formed but could not be followed due to semantic errors.
		423	Locked	WebDAV: the resource that is being accessed is locked.
		424	Failed Dependency	WebDAV: the request failed due to failure of a previous request.
		425	Too Early	The server is unwilling to risk processing a request that might be replayed.
		426	Upgrade Required	The server refuses to perform the request using the current protocol but might be willing after a protocol upgrade. The required protocol is sent in an Upgrade header.
		428	Precondition Required	The origin server requires the request to be conditional, to prevent the 'lost update' problem.
		429	Too Many Requests	The user has sent too many requests in a given amount of time (rate limiting).
		431	Request Header Fields Too Large	The server is unwilling to process the request because its header fields are too large.
		451	Unavailable For Legal Reasons	The user agent requested a resource that cannot legally be provided, such as a web page censored by a government.
		500	Internal Server Error	The server has encountered a situation it does not know how to handle. Generic error when no more appropriate 5xx code fits.
		501	Not Implemented	The request method is not supported by the server and cannot be handled.
		502	Bad Gateway	The server, while working as a gateway, got an invalid response needed to handle the request.
		503	Service Unavailable	The server is not ready to handle the request. Common causes are maintenance or overload. Should be used for temporary conditions.
		504	Gateway Timeout	The server is acting as a gateway and cannot get a response in time.
		505	HTTP Version Not Supported	The HTTP version used in the request is not supported by the server.
		506	Variant Also Negotiates	Internal configuration error: the chosen variant is configured to engage in content negotiation itself, resulting in circular references.
		507	Insufficient Storage	WebDAV: the server is unable to store the representation needed to successfully complete the request.
		508	Loop Detected	WebDAV: the server detected an infinite loop while processing the request.
		510	Not Extended	The request declares an HTTP extension (RFC 2774) that should be used to process the request, but the extension is not supported.
		511	Network Authentication Required	The client needs to authenticate to gain network access.
	EOF
		fzf --delimiter='\t' \
			--query="$*" \
			--with-nth=1,2 \
			--preview='printf "%s %s\n\n" {1} {2}; printf "%s" {3} | sed "s/\. /.\n/g"' \
			--preview-window='right:50%:wrap' \
			--bind="enter:become(code={1}; case \$code in 102) url='$mdn#102_processing' ;; 305) url='$mdn#305_use_proxy' ;; 306) url='$mdn#306_unused' ;; *) url='$mdn/'\$code ;; esac; '$browser' \"\$url\")" \
			--header='<enter>: Open MDN page for status code' \
			--header-border --input-border \
			--color='input-border:green,header:bright-black,header-border:bright-black'
}

export -f http-status
