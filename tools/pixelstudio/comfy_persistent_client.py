"""Keep local bulk queue traffic on persistent sockets; never retry POSTs."""
import http.client
from urllib.parse import urlsplit
import queue_h3_animations as q

class PersistentClient(q.Client):
    def __init__(self,url,timeout=60):
        super().__init__(url,timeout)
        parsed=urlsplit(url)
        cls=http.client.HTTPSConnection if parsed.scheme=='https' else http.client.HTTPConnection
        self.connection=cls(parsed.hostname,parsed.port,timeout=timeout)
    def request(self,path,method='GET',body=None,headers=None):
        try:
            self.connection.request(method,path,body=body,headers=headers or {})
            response=self.connection.getresponse();data=response.read()
            if response.status>=400:
                raise q.HTTPBatchError(response.status,f'{method} {path}: HTTP {response.status}: {data.decode(errors="replace")[:5000]}')
            return data
        except q.HTTPBatchError:raise
        except (http.client.HTTPException,TimeoutError,OSError) as exc:
            self.connection.close()
            raise q.BatchError(f'{method} {self.url+path}: {exc}; no automatic retry performed') from exc
