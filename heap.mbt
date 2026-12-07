///|
priv struct QueueItem {
  distance : Int64
  node : Int32
}

///|
fn before(a : QueueItem, b : QueueItem) -> Bool {
  a.distance < b.distance || (a.distance == b.distance && a.node < b.node)
}

///|
fn queue_push(heap : Array[QueueItem], item : QueueItem) -> Unit {
  heap.push(item)
  let mut index = heap.length() - 1
  while index > 0 {
    let parent = (index - 1) / 2
    if !before(item, heap[parent]) {
      break
    }
    heap[index] = heap[parent]
    index = parent
  }
  heap[index] = item
}

///|
fn queue_pop(heap : Array[QueueItem]) -> QueueItem? {
  if heap.is_empty() {
    return None
  }
  let result = heap[0]
  let last = heap[heap.length() - 1]
  ignore(heap.pop())
  if !heap.is_empty() {
    let mut index = 0
    while index * 2 + 1 < heap.length() {
      let mut child = index * 2 + 1
      if child + 1 < heap.length() && before(heap[child + 1], heap[child]) {
        child += 1
      }
      if !before(heap[child], last) {
        break
      }
      heap[index] = heap[child]
      index = child
    }
    heap[index] = last
  }
  Some(result)
}
