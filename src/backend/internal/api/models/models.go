package models

import (
	"encoding/json"
	"io"
	"sync"
)

type Request struct {
	ID     int             `json:"id"`
	Method string          `json:"method"`
	Params json.RawMessage `json:"params"`
}

type Response struct {
	ID     int         `json:"id"`
	Result interface{} `json:"result,omitempty"`
	Error  string      `json:"error,omitempty"`
	// AfterSend runs once this response is written, so it can stream events on the same connection.
	AfterSend func(encoder *SyncEncoder) `json:"-"`
}

type Event struct {
	Method string      `json:"method"`
	Params interface{} `json:"params"`
}

// SyncEncoder lets responses and events share one connection safely.
type SyncEncoder struct {
	mu      sync.Mutex
	encoder *json.Encoder
}

func NewSyncEncoder(writer io.Writer) *SyncEncoder {
	return &SyncEncoder{encoder: json.NewEncoder(writer)}
}

func (syncEncoder *SyncEncoder) Encode(value interface{}) error {
	syncEncoder.mu.Lock()
	defer syncEncoder.mu.Unlock()
	return syncEncoder.encoder.Encode(value)
}
