package thumbnail

import (
	"sync"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

// ============================
// Config
// ============================

const queueCapacity = 256

// ============================
// Types
// ============================

type Queue struct {
	jobs     chan Job
	mu       sync.Mutex
	inflight map[string]struct{}
	onReady  func(Ready)
}

// ============================
// Main logic
// ============================

// NewQueue starts workers that generate queued thumbnails and report each one through onReady.
func NewQueue(workers int, onReady func(Ready)) *Queue {
	queue := &Queue{
		jobs:     make(chan Job, queueCapacity),
		inflight: make(map[string]struct{}),
		onReady:  onReady,
	}
	for range workers {
		go queue.work()
	}
	return queue
}

// Enqueue adds a job without blocking. It returns false when the same output is already queued or the queue is full.
func (queue *Queue) Enqueue(job Job) bool {
	queue.mu.Lock()
	if _, busy := queue.inflight[job.DstPath]; busy {
		queue.mu.Unlock()
		return false
	}
	queue.inflight[job.DstPath] = struct{}{}
	queue.mu.Unlock()

	select {
	case queue.jobs <- job:
		return true
	default:
		queue.finish(job)
		logger.Printf("Thumbnail queue full, skipped %s", job.ID)
		return false
	}
}

func (queue *Queue) work() {
	for job := range queue.jobs {
		queue.run(job)
	}
}

func (queue *Queue) run(job Job) {
	defer queue.finish(job)
	if err := Generate(job); err != nil {
		logger.Error("Failed to generate thumbnail for %s: %v", job.ID, err)
		return
	}
	queue.onReady(Ready{ID: job.ID, ThumbPath: ProtocolPath(job.DstPath)})
}

func (queue *Queue) finish(job Job) {
	queue.mu.Lock()
	defer queue.mu.Unlock()
	delete(queue.inflight, job.DstPath)
}
