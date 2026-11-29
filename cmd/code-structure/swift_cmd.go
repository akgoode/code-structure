package main

import (
	"fmt"
	"os"

	"github.com/akgoode/code-structure/internal/swiftscan"
	"github.com/spf13/cobra"
)

var swiftCmd = &cobra.Command{
	Use:   "swift <directory>",
	Short: "Scan Swift source into structural JSON inventory (needs tools/swift-scanner)",
	Args:  cobra.ExactArgs(1),
	RunE: func(cmd *cobra.Command, args []string) error {
		result, err := swiftscan.Scan(args[0])
		if err != nil {
			return err
		}

		if _, err := os.Stdout.Write(result); err != nil {
			return fmt.Errorf("writing output: %w", err)
		}
		return nil
	},
}

func init() {
	rootCmd.AddCommand(swiftCmd)
}
